// IndexAccessStatment.cpp
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/LiteralStatements.h>

#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

#include <omniscript/Core.h>
#include <omniscript/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Symboltable.h>
#include <omniscript/SafeRegions.h>
#include <omniscript/SafeConstant.h>
#include <omniscript/SafeRanges.h>
#include <omniscript/FixSuggestions.h>
#include <cctype>
#include <omniscript/Types/DerivedTypes.h>

namespace Omniscript {

namespace {

// Line `line` (1-based) of `path`, without its line ending; "" when unreadable.
std::string sourceLine(const std::string& path, size_t line) {
    std::ifstream file(path);
    std::string text;
    for (size_t n = 0; n < line; ++n)
        if (!std::getline(file, text)) return "";
    if (!text.empty() && text.back() == '\r') text.pop_back();
    return text;
}

// Source text of the index whose span starts at `col` (1-based) on `text`: up to the `]` that closes it.
std::string indexText(const std::string& text, size_t col) {
    if (col == 0 || col > text.size()) return "";
    int depth = 0;
    for (size_t i = col - 1; i < text.size(); ++i) {
        const char c = text[i];
        if (c == '(' || c == '[') ++depth;
        else if (c == ')' || c == ']') {
            if (depth == 0) {
                std::string out = text.substr(col - 1, i - (col - 1));
                while (!out.empty() && std::isspace(static_cast<unsigned char>(out.back()))) out.pop_back();
                return out;
            }
            --depth;
        } else if (c == '"' || c == '\'' || c == '`' || c == ';') return "";
    }
    return "";
}

// `a[i] = v;` on a line of its own -> `if (i < 6) { a[i] = v; }`. Declarations stay unwrapped:
// the guard's braces would hide the name from the code after it.
void addGuardFix(const FileSpan& at, const std::string& line, const std::string& index, bool needsLower,
                 uint64_t size) {
    const size_t first = line.find_first_not_of(" \t");
    if (first == std::string::npos || index.empty()) return;
    std::string body = line.substr(first);
    while (!body.empty() && std::isspace(static_cast<unsigned char>(body.back()))) body.pop_back();
    if (body.size() < 2 || body.back() != ';' || body.find_first_of("{}") != std::string::npos) return;
    if (body.find("//") != std::string::npos) return;
    for (const char* kw : {"let ", "const ", "var ", "return", "static "})
        if (body.rfind(kw, 0) == 0) return;

    const bool simple = std::all_of(index.begin(), index.end(), [](char c) {
        return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '.';
    });
    const std::string idx = simple ? index : "(" + index + ")";
    const std::string test = (needsLower ? idx + " >= 0 && " : std::string()) + idx + " < " + std::to_string(size);
    FixSuggestions::Fix fix{at.start.line, first, first + body.size(), "if (" + test + ") { " + body + " }",
                            body, "Only run this when " + test};
    fix.anchorLine = at.start.line;
    fix.anchorCol = at.start.col;
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

// The index is a loop counter whose literal limit lets it run past the array: offer the array's size.
void addLimitFix(const FileSpan& at, const SafeRanges::Entry& counter, uint64_t size) {
    const auto& lim = counter.limit;
    if (!lim.literal || !lim.at.hasPosition() || lim.at.start.filePath != at.start.filePath) return;
    const std::string line = sourceLine(lim.at.start.filePath, lim.at.start.line);
    const std::string old = std::to_string(lim.value);
    const size_t start = lim.at.start.col - 1;
    if (start + old.size() > line.size() || line.compare(start, old.size(), old) != 0) return;
    const std::string replacement = std::to_string(lim.inclusive ? size - 1 : size);
    FixSuggestions::Fix fix{lim.at.start.line, start, start + old.size(), replacement, old,
                            "Stop the loop at " + replacement + (lim.inclusive ? " (the last index)" : " (the array's size)")};
    fix.anchorLine = at.start.line;
    fix.anchorCol = at.start.col;
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

} // namespace

// --safety-check on `container[index]` where the container is a fixed-size array of `size` elements.
void IndexAccess::checkBounds(uint64_t size) {
    const FileSpan at = getSpan();
    const bool strict = SafeRegions::contains(at);
    const std::string sizeText = std::to_string(size);
    const int64_t last = static_cast<int64_t>(size) - 1;

    int64_t k = 0;
    if (safeConstant(index, k)) {
        if (k < 0 || k > last)
            console.reportSafety(strict,
                "Index " + std::to_string(k) + " is out of bounds for an array of " + sizeText + " elements",
                "Use an index from 0 to " + std::to_string(last), at);
        return;
    }

    const SafeRanges::Range r = SafeRanges::rangeOf(index);
    if (r.known && r.lo >= 0 && r.hi <= last) return;   // proven inside: nothing to say

    const std::string line = sourceLine(at.start.filePath, at.start.line);
    const FileSpan isp = index->getSpan();
    std::string text = (isp.hasPosition() && isp.start.line == at.start.line) ? indexText(line, isp.start.col) : "";
    const std::string key = text.empty() ? index->toString() : text;
    const std::string shown = text.empty() ? "this index" : "`" + text + "`";

    if (r.known) {
        // The reachable values are known and some fall outside: say which.
        if (!SafeRanges::firstReport(at.start.filePath, key, size)) return;
        std::string reach = r.lo == r.hi ? std::to_string(r.lo)
                                         : std::to_string(r.lo) + " to " + std::to_string(r.hi);
        std::string help = r.hi > last ? "The largest valid index is " + std::to_string(last)
                                       : "Indexes start at 0";
        if (auto var = std::dynamic_pointer_cast<GetVariable>(index)) {
            if (const auto* counter = SafeRanges::find(var->getName()); counter && counter->limit.literal && r.hi > last) {
                addLimitFix(at, *counter, size);
                help += "; the loop's limit lets it go further";
            }
        }
        addGuardFix(at, line, text, r.lo < 0, size);
        console.reportSafety(strict,
            "Index " + shown + " can be " + reach + ", but the array has " + sizeText + " elements",
            help, at);
        return;
    }

    // Nothing is known about the index: this is a guess, so it can be turned off and is said once per loop.
    auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(index);
    const bool limited = bin && (bin->getOperator().getType() == TokenTypes::Modulo ||
                                 bin->getOperator().getType() == TokenTypes::BitwiseAnd);   // `i % n`, `i & mask`
    if (limited || !SafeRegions::boundsGuesses()) return;
    if (!SafeRanges::firstReport(at.start.filePath, key, size)) return;
    addGuardFix(at, line, text, true, size);
    console.reportSafety(strict,
        "Index " + shown + " might be out of bounds: the array has " + sizeText + " elements",
        "Check that it is below " + sizeText + " before using it, or index with a counted loop "
        "(`for (let i = 0; i < " + sizeText + "; i++)`) so the check can prove it", at);
}

IndexAccess::IndexAccess(std::shared_ptr<Statement> expr, std::shared_ptr<Statement> index) 
    : index(index) {
    this->expr = expr;
}

// Public methods
std::shared_ptr<Statement> IndexAccess::clone() const {
    auto cloned = std::make_shared<IndexAccess>(expr->clone(), index->clone());
    cloned->assignmentValue = assignmentValue ? assignmentValue->clone() : nullptr;
    
    cloned->arguments.reserve(arguments.size());
    for (const auto& arg : arguments) {
        cloned->arguments.push_back(arg->clone());
    }
    cloned->isCall = isCall;
    cloned->setSpan(getSpan());
    return cloned;
}

std::shared_ptr<Expression> IndexAccess::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    
    // Resolve container expression (handles chaining)
    auto containerExpr = resolveContainerExpression(scope);
    if (!containerExpr) {
        return nullptr;
    }
    
    // Operator overloading: `a[i]` on a user type that defines `can []` calls a.operator[](i); `a[i] = v` calls
    // a.operator[]=(i, v). Arrays, pointers and everything else keep the builtin behaviour below.
    if (!isCall) {
        auto containerType = containerExpr->getType();
        if (assignmentValue) {
            if (hasOperatorMethod(scope, containerType, "[]=")) {
                auto access = std::make_shared<MemberAccess>(expr, "operator[]=");
                access->setArguments({ index, assignmentValue });
                access->setSpan(getSpan());
                return access->express(scope);
            }
            if (hasOperatorMethod(scope, containerType, "[]")) {
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Type '%s' defines operator[] but not operator[]=, so its elements cannot be assigned",
                                     containerType->toString().c_str()),
                    "Add `can []= (index: ..., value: ...) => bool { ... }` to the type.",
                    getSpan()
                );
                return nullptr;
            }
        } else if (hasOperatorMethod(scope, containerType, "[]")) {
            auto access = std::make_shared<MemberAccess>(expr, "operator[]");
            access->setArguments({ index });
            access->setSpan(getSpan());
            return access->express(scope);
        }
    }

    // Resolve index expression
    auto indexExprValue = resolveIndexExpression(scope);
    if (!indexExprValue) {
        return nullptr;
    }
    
    // Validate container type and get element type
    auto elementType = validateAndGetElementType(containerExpr->getType());
    if (!elementType) {
        return nullptr;
    }
    
    setType(elementType);
    
    // `safe`: a constant index outside a fixed-size array is an error (reads and writes alike).
    if (SafeRegions::contains(getSpan())) {
        auto containerType = containerExpr->getType();
        int64_t k = 0;
        if (containerType && containerType->isFixedArray() && safeConstant(index, k)) {
            auto fixed = std::dynamic_pointer_cast<FixedArrayType>(containerType);
            if (fixed && fixed->size > 0 && (k < 0 || static_cast<uint64_t>(k) >= fixed->size)) {
                auto sp = index->getSpan();
                console.reportError(
                    Console::TYPE_ERROR,
                    "Constant index " + std::to_string(k) + " is out of bounds for an array of " +
                        std::to_string(fixed->size) + " elements",
                    "To resolve this:\n1. Use an index between 0 and " + std::to_string(fixed->size - 1),
                    sp.hasPosition() ? sp : getSpan()
                );
                return nullptr;
            }
        }
    }
    
    // --safety-check: indexes into a fixed-size array that are, or might be, outside it.
    if (SafeRegions::linting(getSpan())) {
        auto fixed = std::dynamic_pointer_cast<FixedArrayType>(containerExpr->getType());
        if (fixed && fixed->size > 0) checkBounds(fixed->size);
    }
    
    // Handle assignment if present
    auto assignmentExpr = processAssignment(scope);
    if (assignmentValue && !assignmentExpr) {
        return nullptr;
    }
    
    // Create the index access expression
    auto result = std::make_shared<IndexAccessExpression>(
        containerExpr, indexExprValue, type, assignmentExpr
    );
    
    result->type = type;
    result->setSpan(this->getSpan());
    return result;
}

std::string IndexAccess::toString() const {
    std::string base = "(" + (expr ? expr->toString() : "null") + 
                      "[" + (index ? index->toString() : "null") + "])";
    
    if (isSetter()) {
        return base + " = " + (assignmentValue ? assignmentValue->toString() : "null");
    } else if (isCall) {
        std::string argsStr = "(";
        for (size_t i = 0; i < arguments.size(); ++i) {
            argsStr += arguments[i] ? arguments[i]->toString() : "null";
            if (i + 1 < arguments.size()) argsStr += ", ";
        }
        argsStr += ")";
        return "Call: " + base + argsStr;
    } else {
        return "Get: " + base;
    }
}

std::string IndexAccess::formatError(const std::string& msg) const {
    return "Error in '" + toString() + "'.\n" + msg;
}

// Private helper method implementations
std::shared_ptr<Expression> IndexAccess::resolveContainerExpression(SymbolTableType scope) {
    // Handle chained index access (e.g., arr[0][1][2])
    if (auto indexAcc = std::dynamic_pointer_cast<IndexAccess>(expr)) {
        DEBUG_LOG("Resolving chained index access: " + indexAcc->toString());
        auto baseExpr = indexAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve chained index access:\n"
                                   "1. Check each index in the chain is valid\n"
                                   "2. Verify intermediate arrays are initialized\n"
                                   "3. Add debug output for each access step";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate chained index access base expression",
                suggestion,
                indexAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // Handle member access as container (e.g., obj.array[index])
    if (auto memberAcc = std::dynamic_pointer_cast<MemberAccess>(expr)) {
        DEBUG_LOG("Resolving member access as container: " + memberAcc->toString());
        auto baseExpr = memberAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve member access:\n"
                                   "1. Verify the base object exists\n"
                                   "2. Check member accessibility\n"
                                   "3. Ensure proper initialization";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate member access container expression",
                suggestion,
                memberAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // Handle arrow access as container (e.g., ptr->array[index])
    if (auto arrowAcc = std::dynamic_pointer_cast<ArrowAccess>(expr)) {
        DEBUG_LOG("Resolving arrow access as container: " + arrowAcc->toString());
        auto baseExpr = arrowAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve arrow access:\n"
                                   "1. Verify the pointer is initialized\n"
                                   "2. Check pointer type compatibility\n"
                                   "3. Add debug output before access";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate arrow access container expression",
                suggestion,
                arrowAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // General case - evaluate the container expression
    auto containerExpr = expr->express(scope);
    if (!containerExpr) {
        std::string suggestion = "To resolve container expression:\n"
                               "1. Check variable is declared\n"
                               "2. Verify proper initialization\n"
                               "3. Add debug output before access";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate container expression for index access",
            suggestion,
            expr->getSpan()
        );
        return nullptr;
    }
    
    DEBUG_LOG("Resolved container expression: " + containerExpr->getType()->toString());
    return containerExpr;
}

std::shared_ptr<Expression> IndexAccess::resolveIndexExpression(SymbolTableType scope) {
    // Handle complex index expressions (e.g., arr[obj.index], arr[func()])
    if (auto memberAcc = std::dynamic_pointer_cast<MemberAccess>(index)) {
        DEBUG_LOG("Resolving member access as index: " + memberAcc->toString());
        auto indexExpr = memberAcc->express(scope);
        if (!indexExpr) {
            std::string suggestion = "To resolve member access index:\n"
                                   "1. Verify the base object exists\n"
                                   "2. Check member accessibility\n"
                                   "3. Ensure proper initialization";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate member access index expression",
                suggestion,
                memberAcc->getSpan()
            );
            return nullptr;
        }
        return indexExpr;
    }
    
    if (auto arrowAcc = std::dynamic_pointer_cast<ArrowAccess>(index)) {
        DEBUG_LOG("Resolving arrow access as index: " + arrowAcc->toString());
        auto indexExpr = arrowAcc->express(scope);
        if (!indexExpr) {
            std::string suggestion = "To resolve arrow access index:\n"
                                   "1. Verify the pointer is initialized\n"
                                   "2. Check pointer type compatibility\n"
                                   "3. Add debug output before access";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate arrow access index expression",
                suggestion,
                arrowAcc->getSpan()
            );
            return nullptr;
        }
        return indexExpr;
    }
    
    // General case - evaluate the index expression
    auto indexExprValue = index->express(scope);
    if (!indexExprValue) {
        std::string suggestion = "To resolve index expression:\n"
                               "1. Check index expression is valid\n"
                               "2. Verify proper initialization\n"
                               "3. Add debug output for index value";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate index expression",
            suggestion,
            index->getSpan()
        );
        return nullptr;
    }
    
    // Validate that index is numeric type
    auto indexType = indexExprValue->getType();
    if (!indexType->isInteger() && !indexType->isFloat()) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Use a numeric type for indexing\n"
            "2. Available conversions:\n"
            " - Explicit cast: `(%s)value`\n"
            " - Ensure index is an integer or float\n"
            "3. Verify index expression type",
            indexType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Index must be a numeric type, got: '%s'",
                             indexType->toString().c_str()),
            suggestion,
            index->getSpan()
        );
        return nullptr;
    }
    
    DEBUG_LOG("Resolved index expression: " + indexType->toString());
    return indexExprValue;
}

std::shared_ptr<Type> IndexAccess::validateAndGetElementType(
    std::shared_ptr<Type> containerType) {
    
    if (containerType->isArray()) {
        // The element type lives on ArrayType; the base Type::elementType field is never set for arrays.
        auto elementType = containerType->getElementType();
        if (!elementType) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure array type is properly defined\n"
                                   "2. Check array declaration for element type\n"
                                   "3. Verify type imports";
            console.reportError(
                Console::TYPE_ERROR,
                "Array type missing element type information",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        DEBUG_LOG("Array element type: " + elementType->toString());
        return elementType;
    }
    
    if (containerType->isPointer()) {
        // One level only: void** -> void*, P* -> P. (getBasePointeeType strips ALL levels.)
        auto pointeeType = containerType->getPointeeType();
        if (!pointeeType) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure pointer type is properly defined\n"
                                   "2. Check pointer declaration for pointee type\n"
                                   "3. Verify type imports";
            console.reportError(
                Console::TYPE_ERROR,
                "Pointer type missing pointee type information",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        DEBUG_LOG("Pointer pointee type: " + pointeeType->toString());
        return pointeeType;
    }
    
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Declare as array or pointer: `%s`\n"
        "2. Check container type declaration\n"
        "3. Verify type compatibility",
        containerType->toString().c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("Index access requires an array or pointer type, got: '%s'",
                         containerType->toString().c_str()),
        suggestion,
        getSpan()
    );
    return nullptr;
}

std::shared_ptr<Expression> IndexAccess::processAssignment(SymbolTableType scope) {
    if (!assignmentValue) {
        return nullptr;
    }
    
    extendContextOf(assignmentValue);
    
    if (auto constructor = std::dynamic_pointer_cast<ObjectConstructorStatement>(assignmentValue)) {
        constructor->setInstanceName(getName());
    }
    
    // Give an untyped numeric literal the element type BEFORE expressing it, as `let x: u8 = 300;` does.
    // Otherwise `arr[1] = 300;` on a u8[] is expressed as an Int32 and wraps to 44 without the "does not fit" warning.
    if (type && (type->isInteger() || type->isFloat())) {
        if (auto lit = std::dynamic_pointer_cast<Literal>(assignmentValue)) {
            if (auto typedValue = std::dynamic_pointer_cast<TypedStatement>(assignmentValue)) {
                if (!typedValue->getType() || typedValue->getType()->isInvalid()) {
                    typedValue->setType(type);
                    typedValue->setRootType(type);
                }
            }
            (void)lit;
        }
    }

    auto assignmentExpr = assignmentValue->express(scope);
    if (!assignmentExpr) {
        std::string suggestion = "To resolve assignment:\n"
                               "1. Check right-hand expression validity\n"
                               "2. Verify type compatibility\n"
                               "3. Add debug output for the value";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate assignment expression",
            suggestion,
            assignmentValue->getSpan()
        );
        return nullptr;
    }
    
    // Validate assignment type compatibility
    if (type && assignmentExpr->getType()) {
        // Numeric literals/values convert implicitly to numeric element types
        // (e.g. `vertices[0] = -1.0;` where vertices is float[] and -1.0 is Double).
        auto srcType = assignmentExpr->getType();
        const bool bothNumeric =
            (srcType->isInteger() || srcType->isFloat()) &&
            (type->isInteger() || type->isFloat());
        if (!bothNumeric && !Type::isSameOrCastableTo(srcType, type)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits",
                type->toString().c_str(),
                type->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Cannot assign '%s' to '%s'",
                                 assignmentExpr->getType()->toString().c_str(),
                                 type->toString().c_str()),
                suggestion,
                assignmentValue->getSpan()
            );
            return nullptr;
        }
    }
    
    DEBUG_LOG("Processed assignment: " + assignmentExpr->toString());
    return assignmentExpr;
}

} // namespace Omniscript