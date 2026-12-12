// src/Statements/ExpressionStatements.cpp
#include <omniscript/Semantic/Genericinstantiator.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Diagnostics/FixSuggestions.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Types/BaseType.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Expressions/VariableAccessExpression.h>
#include <omniscript/Expressions/Expressions.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Safety/SafeConstant.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/SafeRanges.h>
#include <omniscript/Expressions/NullableExpressions.h>

namespace Omniscript {

// Bit width of a fixed-size integer type, or 0 for anything else (floats, pointers, 128+ bit, unknown).
static int fixedIntWidth(const std::shared_ptr<Type>& t) {
    if (!t || t->isPointer() || t->isNullable()) return 0;
    switch (t->getKind()) {
        case Kind::Int8:  case Kind::UInt8:  return 8;
        case Kind::Int16: case Kind::UInt16: return 16;
        case Kind::Int32: case Kind::UInt32: return 32;
        case Kind::Int64: case Kind::UInt64: return 64;
        default: return 0;
    }
}


std::string canonicalTypeName(const std::string& name);

// C2b (ParseObjects.cpp)
bool isInterfaceName(const std::string& n);
bool typePromisesInterface(const std::string& type, const std::string& iface);

namespace {
// `T*` to `I*` where T promises I (`T can I`): an `==` / `!=` between them compares the object pointers.
bool isInterfaceUpcastPtr(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to || !from->isPointer() || !to->isPointer()) return false;
    auto f = std::dynamic_pointer_cast<UserDefinedType>(from->getPointeeType());
    auto t = std::dynamic_pointer_cast<UserDefinedType>(to->getPointeeType());
    return f && t && f->name != t->name && isInterfaceName(t->name) && !isInterfaceName(f->name) &&
           typePromisesInterface(f->name, t->name);
}
// `can <op>` methods are ordinary methods named '<Type>.operator<op>' (see Parser::parseStruct).
const char* operatorSuffix(TokenTypes t) {
    switch (t) {
        case TokenTypes::Plus: return "+";           case TokenTypes::Minus: return "-";
        case TokenTypes::Multiply: return "*";       case TokenTypes::Divide: return "/";
        case TokenTypes::Modulo: return "%";         case TokenTypes::Equals: return "==";
        case TokenTypes::NotEquals: return "!=";     case TokenTypes::LessThan: return "<";
        case TokenTypes::GreaterThan: return ">";    case TokenTypes::LessEqual: return "<=";
        case TokenTypes::GreaterEqual: return ">=";  case TokenTypes::BitwiseAnd: return "&";
        case TokenTypes::BitwiseOr: return "|";      case TokenTypes::BitwiseXor: return "^";
        case TokenTypes::ShiftLeft: return "<<";     case TokenTypes::ShiftRight: return ">>";
        default: return nullptr;
    }
}
} // namespace

// True when `t` is a user struct/class VALUE type that defines operator<suffix>.
bool hasOperatorMethod(SymbolTableType scope, const std::shared_ptr<Type>& t, const std::string& suffix) {
    if (!t || t->isNull() || t->isInvalid()) return false;
    // Value operands only: `p == nullptr` on a `T*` is a pointer comparison, never a call to T.operator==.
    if (t->isPointer()) return false;
    auto udt = std::dynamic_pointer_cast<UserDefinedType>(t);
    if (!udt) return false;
    // A generic instance is created lazily. Make it exist before looking for its operators, otherwise
    // `xs += v` as the first use of a `List<T>` finds none (member calls already do this).
    if (!udt->templateName.empty() && !udt->typeArgs.empty() &&
        GenericInstantiator::hasTemplate(udt->templateName)) {
        GenericInstantiator::ensureInstance(udt);
    }
    for (const std::string& n : { udt->name, canonicalTypeName(udt->name) }) {
        const std::string method = n + ".operator" + suffix;
        if (scope->get(method) || !scope->getOverloads(method).empty()) return true;
    }
    return false;
}

// `can as T` hook: stored as the method 'Type.operatoras:<T>' (no spaces, so it is a safe symbol name).
// Parser (ParseObjects.cpp) and ASTCast::express (LiteralStatements.cpp) both build the name with this function.
// `can implicit as T` hooks are stored under 'implicit-as:<T>' so the compiler knows it may call them on its own.
std::string castHookSuffix(const std::shared_ptr<Type>& target, bool implicitHook) {
    std::string s = target ? target->toString() : std::string();
    s.erase(std::remove(s.begin(), s.end(), ' '), s.end());
    return (implicitHook ? "implicit-as:" : "as:") + s;
}

// True when `from` is a user struct/class VALUE type with `can implicit as <to>` (calls and arguments use this).
bool hasImplicitConversion(SymbolTableType scope, const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to || to->isPointer()) return false;
    return hasOperatorMethod(scope, from, castHookSuffix(to, true));
}

std::shared_ptr<Expression> ASTTernaryExpression::express(SymbolTableType scope) {
    setSpan(getSpan());
    if (auto stmt = std::dynamic_pointer_cast<TypedStatement>(truthy)) {
        stmt->setType(type);
    }

    if (auto stmt = std::dynamic_pointer_cast<TypedStatement>(falsey)) {
        stmt->setType(type);
    }

    extendContextOf(condition);
    extendContextOf(truthy);
    extendContextOf(falsey);

    // Evaluate condition, then branches
    std::shared_ptr<Expression> condValue = condition->express(scope);
    if (!condValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check condition expression validity\n"
            "2. Verify condition evaluates to boolean\n"
            "3. Add debug output for condition\n"
            "4. Condition expression: %s",
            condition->toString().c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Ternary expression has invalid condition",
            suggestion,
            condition->getSpan()
        );
        return nullptr;
    }

    std::shared_ptr<Expression> trueValue;
    {   // --safety-check: `i < n ? a[i] : 0` knows `i < n` in its true branch (SafeRanges.h).
        SafeRanges::Narrowing guard(SafeRegions::checkEverything(), condition);
        trueValue = truthy->express(scope);
    }
    if (!trueValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check truthy branch expression validity\n"
            "2. Verify type compatibility\n"
            "3. Add debug output for truthy value\n"
            "4. Truthy expression: %s",
            truthy->toString().c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Ternary expression has invalid true branch",
            suggestion,
            truthy->getSpan()
        );
        return nullptr;
    }

    std::shared_ptr<Expression> falseValue = falsey->express(scope);
    if (!falseValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check falsey branch expression validity\n"
            "2. Verify type compatibility\n"
            "3. Add debug output for falsey value\n"
            "4. Falsey expression: %s",
            falsey->toString().c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Ternary expression has invalid false branch",
            suggestion,
            falsey->getSpan()
        );
        return nullptr;
    }

    // The result type is computed into a local. Writing it back into `type` made the next express() of
    // this node (the AST is expressed more than once) push that type onto BOTH branches via setType()
    // above, e.g. the type of the shorter string literal onto the longer one, which then failed.
    std::shared_ptr<Type> resultType = type;
    if (Type::isSameOrCastableTo(trueValue->getType(), falseValue->getType())) {
        resultType = falseValue->getType();
    } else if (Type::isSameOrCastableTo(falseValue->getType(), trueValue->getType())) {
        resultType = trueValue->getType();
    }

    if (resultType) {
        if (!Type::isSameOrCastableTo(trueValue->getType(), resultType)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements for truthy branch\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits\n"
                "4. Expected type: %s\n"
                "5. Actual type: %s",
                resultType->toString().c_str(),
                resultType->toString().c_str(),
                resultType->toString().c_str(),
                trueValue->getType()->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Type mismatch in ternary expression: cannot use truthy value of type '%s' as '%s'",
                                   trueValue->getType()->toString().c_str(),
                                   resultType->toString().c_str()),
                suggestion,
                truthy->getSpan()
            );
        } else if (!Type::isSameOrCastableTo(falseValue->getType(), resultType)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements for falsey branch\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits\n"
                "4. Expected type: %s\n"
                "5. Actual type: %s",
                resultType->toString().c_str(),
                resultType->toString().c_str(),
                resultType->toString().c_str(),
                falseValue->getType()->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Type mismatch in ternary expression: cannot use falsey value of type '%s' as '%s'",
                                   falseValue->getType()->toString().c_str(),
                                   resultType->toString().c_str()),
                suggestion,
                falsey->getSpan()
            );
        }
    }

    auto ternaryExpr = std::make_shared<TernaryExpression>(
        condValue, trueValue, falseValue, resultType
    );
    ternaryExpr->setSpan(this->getSpan());
    return ternaryExpr;
}

std::shared_ptr<Expression> ASTBinaryExpression::express(SymbolTableType scope) {
    setSpan(getSpan());
    // An operand the parser could not build (it has already reported the syntax error) is a null node here.
    // Everything below dereferences both operands, so stop instead of crashing on an incomplete expression such as `a ==`.
    if (!left || !right) return nullptr;
    // Operand nodes that have not been expressed yet carry no span (literals and nested binaries set it
    // lazily in express()), which made errors print without a location. Fall back to this node's span.
    auto spanOf = [&](const auto& operand) {
        if (operand) {
            auto sp = operand->getSpan();
            if (sp.start.line != 0 || sp.start.col != 0) return sp;
        }
        return this->getSpan();
    };

    DEBUG_LOG("Evaluating binary expression: " + toString());

    DEBUG_LOG("Left expression: " + (left ? left->toString() : "null"));
    DEBUG_LOG("The operation is '" + op.getValue() + "'.");
    DEBUG_LOG("Right expression: " + (right ? right->toString() : "null"));
    if (type) {
        DEBUG_LOG("The binary expression's type is '" + type->toString() + "'.");
    }

    extendContextOf(left);
    extendContextOf(right);

    // An operand with no type yet is expressed on a clone (temp scope) to learn its type, and then again for real
    // at the end of this function. For nested operands that doubles the work at every level: `a || b || c || ...`
    // with n terms costs 2^n. Remember the original nodes so the temp result can be reused (see leftValue below).
    const auto leftOrig = left;
    const auto rightOrig = right;

    std::shared_ptr<Type> leftType = nullptr;
    std::shared_ptr<Type> rightType = nullptr;

    auto leftTyped = std::dynamic_pointer_cast<TypedStatement>(left);
    auto rightTyped = std::dynamic_pointer_cast<TypedStatement>(right);

    if (auto leftLiteral = std::dynamic_pointer_cast<Literal>(left)) {
        if (type) {
            leftType = type;
        } else {
            leftType = leftLiteral->getRootType();
        }
    } else if (leftTyped) {
        leftType = leftTyped->getType();
    } else {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check left operand declaration\n"
            "2. Add explicit type annotation if needed\n"
            "3. Verify expression validity\n"
            "4. Left operand: %s",
            left->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Left operand '%s' has no type or is not a typed statement",
                               left->toString().c_str()),
            suggestion,
            spanOf(left)
        );
    }

    if (auto rightLiteral = std::dynamic_pointer_cast<Literal>(right)) {
        if (type) {
            rightType = type;
        } else {
            rightType = rightLiteral->getRootType();
        }
    } else if (rightTyped) {
        rightType = rightTyped->getType();
    } else {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check right operand declaration\n"
            "2. Add explicit type annotation if needed\n"
            "3. Verify expression validity\n"
            "4. Right operand: %s",
            right->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Right operand '%s' has no type or is not a typed statement",
                               right->toString().c_str()),
            suggestion,
            spanOf(right)
        );
        return left->express(scope);
    }

    // `safe`: constant undefined behaviour is an error.
    if (SafeRegions::contains(getSpan())) {
        const TokenTypes t = op.getType();
        const int width = fixedIntWidth(leftType);
        int64_t rhs = 0, lhs = 0;
        if (safeConstant(right, rhs)) {
            std::string problem;
            std::string help;
            const bool isDivision = t == TokenTypes::Divide || t == TokenTypes::Modulo;
            if (isDivision && rhs == 0 && leftType && leftType->isInteger()) {
                problem = "Division or modulo by constant zero";
                help = "To resolve this:\n1. Use a non-zero divisor";
            } else if ((t == TokenTypes::ShiftLeft || t == TokenTypes::ShiftRight) && width &&
                       (rhs < 0 || rhs >= width)) {
                problem = "Shift count " + std::to_string(rhs) + " is out of range for a " +
                          std::to_string(width) + "-bit integer";
                help = "To resolve this:\n1. Use a shift count between 0 and " + std::to_string(width - 1);
            } else if (isDivision && rhs == -1 && (width == 32 || width == 64) && safeConstant(left, lhs) &&
                       lhs == (width == 32 ? static_cast<int64_t>(INT32_MIN) : INT64_MIN)) {
                problem = "Minimum integer divided by -1 overflows";
                help = "To resolve this:\n1. Change the dividend or the divisor";
            }
            if (!problem.empty()) {
                console.reportError(Console::TYPE_ERROR, problem, help, getSpan());
                return nullptr;
            }
        }
    }

    std::shared_ptr<Expression> leftResult;
    std::shared_ptr<Expression> rightResult;
    
    // An arithmetic sub-expression of floats (`0.0 - 1.5`, `2.0 / 3.0`, `(a - b) * 6.0`) must be computed in the
    // type this expression is being evaluated as. Expressed on its own, an all-literal subtree defaults to
    // Double, and that Double is also remembered on the node by an earlier pass (the AST is expressed more than
    // once), so by the time we get here the operand already reports Double and the `type` check below rejects it
    // (Double -> Float). Retype float-typed (or still untyped) arithmetic operands to `type` and let them
    // re-express in it; literals are handled by the `if (type)` block below.
    if (type && type->isFloat() && op.isArithmeticOperator() && !op.isBitwiseOperator() &&
        op.getType() != TokenTypes::ShiftLeft && op.getType() != TokenTypes::ShiftRight) {
        auto pushDown = [&](const auto& operand, std::shared_ptr<Type>& operandType) {
            auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(operand);
            if (!bin || !bin->op.isArithmeticOperator() || bin->op.isBitwiseOperator()) return;
            if (operandType && !operandType->isFloat()) return;                  // int / pointer math: leave alone
            if (auto t = std::dynamic_pointer_cast<TypedStatement>(operand)) t->setType(type);
            operandType = type;
        };
        pushDown(left, leftType);
        pushDown(right, rightType);
    }
        if (!leftType || leftType->isInvalid()) {
        auto tempScope = scope->createChildScope("temp");
        auto leftClone = left->clone();
        auto leftCloneTyped = std::dynamic_pointer_cast<TypedStatement>(leftClone);
        extendContextOf(leftClone);
        leftResult = leftClone->express(tempScope);
        if (!leftResult) return nullptr;
        leftType = leftResult->getType();
        // Defensive fallback: if the result expression's getType() is null
        // (e.g. UnaryExpression shadows Expression::type), recover the type
        // from the AST node — express() sets it as a side effect.
        if ((!leftType || leftType->isInvalid()) && leftCloneTyped) {
            leftType = leftCloneTyped->getType();
        }
        if (!leftType || leftType->isInvalid()) {
            console.reportError(Console::INTERNAL_ERROR,
                "Left operand '" + left->toString() + "' evaluated to a value with no type",
                "This is a compiler bug — an expression node did not set its type. "
                "Check ASTUnaryExpression::express and UnaryExpression::getType.",
                spanOf(left));
            return nullptr;
        }
        DEBUG_LOG("The evaluated left operand type is of type '" + leftType->toString() + "'.");
    }
    
    if (!rightType || rightType->isInvalid()) {
        auto tempScope = scope->createChildScope("temp");
        auto rightClone = right->clone();
        auto rightCloneTyped = std::dynamic_pointer_cast<TypedStatement>(rightClone);
        extendContextOf(rightClone);
        rightResult = rightClone->express(tempScope);
        if (!rightResult) return nullptr;
        rightType = rightResult->getType();
        if ((!rightType || rightType->isInvalid()) && rightCloneTyped) {
            rightType = rightCloneTyped->getType();
        }
        if (!rightType || rightType->isInvalid()) {
            console.reportError(Console::INTERNAL_ERROR,
                "Right operand '" + right->toString() + "' evaluated to a value with no type",
                "This is a compiler bug — an expression node did not set its type.",
                spanOf(right));
            return nullptr;
        }
        DEBUG_LOG("The evaluated right operand type is of type '" + rightType->toString() + "'.");
    }
    
    if (!rightType || rightType->isInvalid()) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check right operand type declaration\n"
            "2. Verify expression validity\n"
            "3. Add debug output for right value\n"
            "4. Right operand: %s",
            right->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Right operand '%s' has an invalid type",
                               right->toString().c_str()),
            suggestion,
            spanOf(right)
        );
        return nullptr;   // rightType is dereferenced below
    }

    // An operand that is a plain variable has not been expressed yet, so getType() above may hold a placeholder
    // (it showed up as 'Int64' for a String). Ask the scope, the same way GetVariable::express does.
    {
        auto freshType = [&](const std::shared_ptr<Statement>& s, const std::shared_ptr<Type>& cur) -> std::shared_ptr<Type> {
            if (auto gv = std::dynamic_pointer_cast<GetVariable>(s)) {
                if (auto e = scope->get(gv->getName())) {
                    if (e->getType()) return e->getType();
                }
            }
            return cur;
        };
        leftType  = freshType(leftOrig,  leftType);
        rightType = freshType(rightOrig, rightType);
    }

    // Null-coalescing `opt ?? fallback`: the payload of a `T?` when present, else the fallback. Same lowering as
    // `opt.valueOr(fallback)` (the fallback is evaluated eagerly).
    if (op.getType() == TokenTypes::NullCoalescing) {
        auto nullable = std::dynamic_pointer_cast<NullableType>(leftType);
        if (!nullable) {
            console.reportError(Console::TYPE_ERROR,
                "The left side of '?" "?' must be an optional (T?), not '" +
                    (leftType ? leftType->toString() : std::string("<no type>")) + "'",
                "To resolve this:\n1. Make the left side optional, e.g. `(text as int?) ?? 0`\n"
                "2. Or drop the '?" "?' if the value can never be null",
                spanOf(left));
            return nullptr;
        }
        auto optExpr = leftOrig->express(scope);
        auto fallbackExpr = rightOrig->express(scope);
        if (!optExpr || !fallbackExpr) return nullptr;
        auto orExpr = std::make_shared<NullableValueOrExpression>(optExpr, fallbackExpr, nullable->innerType);
        orExpr->setSpan(getSpan());
        this->type = nullable->innerType;
        return orExpr;
    }

    // `"text" + 5` is pointer arithmetic (the address 5 bytes into the literal), never a join; it read past the end of
    // the literal and printed nothing. Reject it where a number meets a string LITERAL and point at the template form.
    // Real `char*` variables keep their pointer arithmetic.
    if (op.getType() == TokenTypes::Plus) {
        auto isNumber = [](const std::shared_ptr<Type>& t) {
            return t && !t->isPointer() && !t->isChar(8) && (t->isInteger() || t->isFloat() || t->isBool());
        };
        const bool leftLit  = std::dynamic_pointer_cast<StringLiteral>(leftOrig)  != nullptr;
        const bool rightLit = std::dynamic_pointer_cast<StringLiteral>(rightOrig) != nullptr;
        if ((leftLit && isNumber(rightType)) || (rightLit && isNumber(leftType))) {
            const FileSpan at = getSpan();
            const std::string fix = FixSuggestions::templateFromConcatAt(at.start.filePath, at.start.line, at.start.col);
            console.reportError(Console::TYPE_ERROR,
                "Cannot add a number to a text literal: `\"text\" + number` moves the pointer, it does not join",
                "To resolve this:\n"
                "1. Use a template string: " + (fix.empty() ? std::string("`n = ${value}`") : fix) + "\n"
                "2. Or build a String: Str.String(\"n = \") + Str.String(...) / s.appendInt(value)\n"
                "3. For real pointer arithmetic, use a `char*` variable",
                at);
            return nullptr;
        }
    }

    // String concatenation with text on the left: `"Hello " + name` (or `char* + String`) becomes
    // name.concatLeft("Hello "). `String + text` needs nothing here: String defines `can +`.
    if (op.getType() == TokenTypes::Plus) {
        auto isCStr = [](const std::shared_ptr<Type>& t) {
            return t && t->isPointer() && t->getPointeeType() && t->getPointeeType()->isChar(8);
        };
        auto hasMethod = [&](const std::shared_ptr<Type>& t, const std::string& m) {
            auto udt = std::dynamic_pointer_cast<UserDefinedType>(t);
            if (!udt || t->isPointer()) return false;
            for (const std::string& n : { udt->name, canonicalTypeName(udt->name) }) {
                const std::string full = n + "." + m;
                if (scope->get(full) || !scope->getOverloads(full).empty()) return true;
            }
            return false;
        };
        const bool leftIsText = std::dynamic_pointer_cast<StringLiteral>(leftOrig) || isCStr(leftType);
        if (leftIsText && hasMethod(rightType, "concatLeft")) {
            auto access = std::make_shared<MemberAccess>(rightOrig, "concatLeft");
            access->setArguments({ leftOrig });
            access->setSpan(getSpan());
            return access->express(scope);
        }
    }

    // Operator overloading: `a <op> b` where a's type defines `can <op>` becomes the method call a.operator<op>(b).
    // Primitives, raw pointers and char* never match (hasOperatorMethod needs a user struct/class type).
    if (const char* opSuffix = operatorSuffix(op.getType())) {
        std::string useSuffix;
        bool negate = false;
        if (hasOperatorMethod(scope, leftType, opSuffix)) {
            useSuffix = opSuffix;
        } else if (op.getType() == TokenTypes::NotEquals && hasOperatorMethod(scope, leftType, "==")) {
            useSuffix = "==";      // a != b  ->  !(a == b)
            negate = true;
        }
        if (!useSuffix.empty()) {
            auto access = std::make_shared<MemberAccess>(leftOrig, "operator" + useSuffix);
            access->setArguments({ rightOrig });
            access->setSpan(getSpan());
            std::shared_ptr<Statement> callStmt = access;
            if (negate) {
                auto notExpr = std::make_shared<ASTUnaryExpression>(
                    Token(TokenTypes::LogicalNot, "!"), callStmt, ASTUnaryExpression::Position::Prefix);
                notExpr->setSpan(getSpan());
                callStmt = notExpr;
            }
            return callStmt->express(scope);
        }
    }

    // Pointer arithmetic with a known result type (`let q: u8* = p + 2;`, `p = p + 1;`): the offset is an integer
    // index (i64), not the pointer type, so keep it out of the "operand compatible with result type" check below.
    bool skipRightCheck = false;
    if (type && type->isPointer() && (op.getType() == TokenTypes::Plus || op.getType() == TokenTypes::Minus) &&
        leftType && leftType->isPointer() && !std::dynamic_pointer_cast<Literal>(left)) {
        auto indexType = Type::createPrimitiveType(Kind::Int64);
        if (std::dynamic_pointer_cast<Literal>(right) && !std::dynamic_pointer_cast<StringLiteral>(right)) {
            rightType = indexType;
            if (rightTyped) rightTyped->setType(indexType);
            skipRightCheck = true;
        } else if (!rightType->isPointer() && !rightType->isFloat() && !rightType->isNull() && !rightType->isNullable()) {
            if (!Type::isSame(rightType, indexType)) {
                right = std::make_shared<ASTCast>(right, indexType);
                rightType = indexType;
            }
            skipRightCheck = true;
        }
    }

    // The mirror case, `n + p`: here the LEFT side is the offset. A literal on the left has already been given the
    // result type (a pointer) above, so test the node kind, not just leftType.
    bool skipLeftCheck = false;
    if (type && type->isPointer() && op.getType() == TokenTypes::Plus &&
        rightType && rightType->isPointer() && !std::dynamic_pointer_cast<Literal>(right)) {
        auto indexType = Type::createPrimitiveType(Kind::Int64);
        if (std::dynamic_pointer_cast<IntegerLiteral>(left)) {
            leftType = indexType;
            if (leftTyped) leftTyped->setType(indexType);
            skipLeftCheck = true;
        } else if (!std::dynamic_pointer_cast<Literal>(left) && !leftType->isPointer() && !leftType->isFloat() &&
                   !leftType->isNull() && !leftType->isNullable()) {
            if (!Type::isSame(leftType, indexType)) {
                left = std::make_shared<ASTCast>(left, indexType);
                leftType = indexType;
            }
            skipLeftCheck = true;
        }
    }

    // `q - p`: the result is an element count (i64), whatever type the context expects. Neither pointer operand
    // may be checked against or retyped to that type. A narrower or wider target converts the i64 result.
    if (op.getType() == TokenTypes::Minus && (!type || !type->isPointer()) &&
        leftType && leftType->isPointer() && rightType && rightType->isPointer() &&
        !std::dynamic_pointer_cast<Literal>(left) && !std::dynamic_pointer_cast<Literal>(right)) {
        type = Type::createPrimitiveType(Kind::Int64);
        skipLeftCheck = true;
        skipRightCheck = true;
    }

    if (type) {
        if (!op.isComparisonOperator()) {
            if (skipLeftCheck) {
                // pointer arithmetic: nothing to check or retype on the left
            } else if (Type::isSameOrCastableTo(leftType, type)) {
                if (auto leftLiteral = std::dynamic_pointer_cast<Literal>(left)) {
                    leftType = type;
                    if (leftTyped) leftTyped->setType(type);
                }
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Check left operand type requirements\n"
                    "2. Available conversions:\n"
                    " - Explicit cast: `(%s)value`\n"
                    " - Conversion method: `value.to_%s()`\n"
                    "3. Verify source type implements required traits\n"
                    "4. Left operand type: %s\n"
                    "5. Expected type: %s",
                    type->toString().c_str(),
                    type->toString().c_str(),
                    leftType->toString().c_str(),
                    type->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Left operand '%s' of type '%s' is not compatible with binary expression type '%s'",
                                       left->toString().c_str(),
                                       leftType->toString().c_str(),
                                       type->toString().c_str()),
                    suggestion,
                    spanOf(left)
                );
            }
    
            // A shift runs in its left operand's width, so `(b as u8) << 24` assigned to a u32 lost every bit
            // that left the byte. When the context type is a wider integer, widen the left operand to it first
            // (value-preserving for both << and >>), so no manual cast to i64 is needed.
            if ((op.getType() == TokenTypes::ShiftLeft || op.getType() == TokenTypes::ShiftRight) &&
                !std::dynamic_pointer_cast<Literal>(left)) {
                const int lw = fixedIntWidth(leftType);
                const int tw = fixedIntWidth(type);
                if (lw && tw && tw > lw) {
                    left = std::make_shared<ASTCast>(left, type);
                    leftType = type;
                }
            }

            if (skipRightCheck) {
                // pointer arithmetic: nothing to check or retype on the right
            } else if (Type::isSameOrCastableTo(rightType, type)) {
                if (auto rightLiteral = std::dynamic_pointer_cast<Literal>(right)) {
                    rightType = type;
                    if (rightTyped) rightTyped->setType(type);
                }
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Check right operand type requirements\n"
                    "2. Available conversions:\n"
                    " - Explicit cast: `(%s)value`\n"
                    " - Conversion method: `value.to_%s()`\n"
                    "3. Verify source type implements required traits\n"
                    "4. Right operand type: %s\n"
                    "5. Expected type: %s",
                    type->toString().c_str(),
                    type->toString().c_str(),
                    rightType->toString().c_str(),
                    type->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Right operand '%s' of type '%s' is not compatible with binary expression type '%s'",
                                       right->toString().c_str(),
                                       rightType->toString().c_str(),
                                       type->toString().c_str()),
                    suggestion,
                    spanOf(right)
                );
            }
        }
    }

    if (!type) {
        if (op.isComparisonOperator()) {
            type = resolveType({ "bool" });

            // Retypes a string literal operand to the other side's type for a comparison. Returns false when
            // `operand` is not a string literal, so the caller applies the usual retyping instead.
            // A string literal is itself a pointer (char*), so it can never take the *pointee* of a pointer type
            // (that gave "Cannot cast a char* to a Char"), and it cannot be retyped to a string value type either
            // (that gave "Cannot cast a char* to a String"). Both made StringLiteral::express return null, which
            // broke `s == "abc"` while `"abc" == s` worked (there the variable was retyped instead).
            auto retypeStringLiteral = [](const std::shared_ptr<TypedStatement>& operand, const std::shared_ptr<Type>& other) {
                if (!operand || !std::dynamic_pointer_cast<StringLiteral>(operand)) return false;
                if (!other) return true;
                if (other->isNullable()) {
                    operand->setType(other);                       // `String? == "x"`: StringLiteral wraps it
                } else if (other->isPointer()) {
                    auto pointee = other->getPointeeType();
                    if (pointee && (pointee->isChar(8) || pointee->isChar(16) || pointee->isChar(32) ||
                                    pointee->isString(8) || pointee->isString(16) || pointee->isString(32))) {
                        operand->setType(other);                   // char*, char16*, char32*: pick the encoding
                    }
                }
                return true;                                       // String / Utf8 ...: keep the literal's own type
            };

            // `c == "a"` with a character on the other side is a genuine type error: report it clearly instead of
            // letting the literal fail later in StringLiteral::express.
            auto isCharValue = [](const std::shared_ptr<Type>& t) {
                return t && !t->isPointer() && !t->isNullable() && (t->isChar(8) || t->isChar(16) || t->isChar(32));
            };
            const bool leftIsStrLit = std::dynamic_pointer_cast<StringLiteral>(left) != nullptr;
            const bool rightIsStrLit = std::dynamic_pointer_cast<StringLiteral>(right) != nullptr;
            if ((rightIsStrLit && !leftIsStrLit && isCharValue(leftType)) ||
                (leftIsStrLit && !rightIsStrLit && isCharValue(rightType))) {
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Cannot compare a character ('%s') with a string literal",
                                       (rightIsStrLit ? leftType : rightType)->toString().c_str()),
                    "To resolve this:\n"
                    "1. Use a character literal, e.g. 'a', to compare with a character\n"
                    "2. Or compare against a String value",
                    spanOf(left)
                );
                type = nullptr;   // do not leave the node looking inferred: a second pass would skip this check
                return nullptr;
            }

            if (rightType->isNull() && leftType->isNullable()) {
                // `x == null` on a nullable: give the null literal the nullable's type and keep the
                // operand's own type. Retyping the operand to Null<Unknown> lost the nullable type,
                // and the untyped literal crashed Null::express.
                if (rightTyped) rightTyped->setType(leftType);
            } else if (leftType->isNull() && rightType->isNullable()) {
                if (leftTyped) leftTyped->setType(rightType);
            } else if (std::dynamic_pointer_cast<IntegerLiteral>(right) && !std::dynamic_pointer_cast<IntegerLiteral>(left) &&
                       fixedIntWidth(leftType) && fixedIntWidth(leftType) < 32 && fixedIntWidth(rightType)) {
                // C-style promotion (BUG-003): `i8_var < 200` must compare against 200, not the literal wrapped to
                // 8 bits (-56). Compare in int: widen the narrow variable instead of narrowing the literal.
                auto promoted = Type::createPrimitiveType(Kind::Int32);
                left = std::make_shared<ASTCast>(left, promoted);
                leftType = promoted;
                if (rightTyped) rightTyped->setType(promoted);
            } else if (std::dynamic_pointer_cast<IntegerLiteral>(left) && !std::dynamic_pointer_cast<IntegerLiteral>(right) &&
                       fixedIntWidth(rightType) && fixedIntWidth(rightType) < 32 && fixedIntWidth(leftType)) {
                auto promoted = Type::createPrimitiveType(Kind::Int32);
                right = std::make_shared<ASTCast>(right, promoted);
                rightType = promoted;
                if (leftTyped) leftTyped->setType(promoted);
            } else if (Type::isSameOrCastableTo(rightType, leftType)) {
                if (retypeStringLiteral(rightTyped, leftType)) {
                    // handled
                } else if (leftType->isPointer()) {
                    if (rightTyped) rightTyped->setType(leftType->getPointeeType());
                } else {
                    if (rightTyped) rightTyped->setType(leftType);
                }
            } else if (Type::isSameOrCastableTo(leftType, rightType)) {
                if (retypeStringLiteral(leftTyped, rightType)) {
                    // handled
                } else if (leftType->isPointer()) {
                    if (leftTyped) leftTyped->setType(rightType->getPointeeType());
                } else {
                    if (leftTyped) leftTyped->setType(rightType);
                }
            } else if (isInterfaceUpcastPtr(rightType, leftType) || isInterfaceUpcastPtr(leftType, rightType)) {
                // C2b: `s == &c` with s `Shape*` and Circle promising Shape: types stay as they are, the IR
                // compares the object pointers.
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Check comparison operand types\n"
                    "2. Add explicit casts if needed\n"
                    "3. Verify type compatibility\n"
                    "4. Left type: %s\n"
                    "5. Right type: %s",
                    leftType->toString().c_str(),
                    rightType->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Incompatible comparison types: '%s' (%s) vs '%s' (%s)",
                                       left->toString().c_str(),
                                       leftType->toString().c_str(),
                                       right->toString().c_str(),
                                       rightType->toString().c_str()),
                    suggestion,
                    spanOf(left)
                );
                return nullptr;
            }
        } else if (op.isArithmeticOperator() || op.isBitwiseOperator()) {
            // An untyped literal operand (Int32 by default) must adopt the other operand's type, not the
            // other way round: otherwise `u32 >> 28` / `u32 + 1` picks Int32 (u32 -> i32 is same-size
            // "castable"), the u32 side is cast to i32, and everything downstream is signed.
            // A shift's result type is always its left operand's type, whatever the shift count is.
            const bool isShift = op.getType() == TokenTypes::ShiftLeft || op.getType() == TokenTypes::ShiftRight;
            const bool leftIsLit = std::dynamic_pointer_cast<Literal>(left) != nullptr;
            const bool rightIsLit = std::dynamic_pointer_cast<Literal>(right) != nullptr;
            // Pointer arithmetic: `p + n`, `p - n`, `n + p` (exactly one side a pointer). The integer side must stay an
            // integer (i64 index); typing it as the pointer made `p + 2` fail with "The specified type is '* UInt8' but
            // '2' is an integer". The result is the pointer type; IRGenerator emits the scaled GEP.
            const bool leftPtrT = leftType->isPointer();
            const bool rightPtrT = rightType->isPointer();
            const bool addSubOp = op.getType() == TokenTypes::Plus || op.getType() == TokenTypes::Minus;
            auto notIndexable = [](const std::shared_ptr<Type>& t) {
                return !t || t->isFloat() || t->isNull() || t->isNullable();
            };
            const bool ptrArith = addSubOp && (leftPtrT != rightPtrT) &&
                                  !(rightPtrT && op.getType() == TokenTypes::Minus) &&   // `n - p` is not defined
                                  !notIndexable(leftPtrT ? rightType : leftType);
            if (ptrArith) {
                auto indexType = Type::createPrimitiveType(Kind::Int64);
                type = leftPtrT ? leftType : rightType;
                if (leftPtrT) {
                    if (rightIsLit) {
                        if (rightTyped) rightTyped->setType(indexType);
                    } else if (!Type::isSame(rightType, indexType)) {
                        right = std::make_shared<ASTCast>(right, indexType);
                    }
                } else {
                    if (leftIsLit) {
                        if (leftTyped) leftTyped->setType(indexType);
                    } else if (!Type::isSame(leftType, indexType)) {
                        left = std::make_shared<ASTCast>(left, indexType);
                    }
                }
            } else             if (leftIsLit && rightIsLit) {
                // Two untyped literals: give BOTH the same concrete type. rootType can be a narrow
                // smallest-fit type (e.g. Int8), which made `64 * 64` wrap to 0 in 8 bits.
                // Float literals: leftType is the left literal's smallest-fit rootType, which for 0.0 or
                // 0.00166... is Half. Using it for both operands folded `0.00166 * 365.24` in f16 and lost
                // ~3 digits (nbody). An unsuffixed float literal pair is computed as f64; a suffix
                // (f / l) on either side still wins.
                std::shared_ptr<Type> litType;
                auto leftFloat = std::dynamic_pointer_cast<FloatLiteral>(left);
                auto rightFloat = std::dynamic_pointer_cast<FloatLiteral>(right);
                if (leftFloat && rightFloat) {
                    if (leftFloat->isFloat80 || rightFloat->isFloat80) litType = Type::createPrimitiveType(Kind::X86_FP80);
                    else if (leftFloat->isFloat32 && rightFloat->isFloat32) litType = Type::createPrimitiveType(Kind::Float);
                    else litType = Type::createPrimitiveType(Kind::Double);
                } else if (leftFloat || rightFloat) {
                    // float literal with an integer literal: the float side decides
                    auto f = leftFloat ? leftFloat : rightFloat;
                    litType = f->isFloat80 ? Type::createPrimitiveType(Kind::X86_FP80)
                            : f->isFloat32 ? Type::createPrimitiveType(Kind::Float)
                            : Type::createPrimitiveType(Kind::Double);
                } else if (std::dynamic_pointer_cast<IntegerLiteral>(left) &&
                           std::dynamic_pointer_cast<IntegerLiteral>(right)) {
                    // Int32 by default, but a literal that does not fit 32 bits (e.g. 3217031168 + 512) must not be
                    // narrowed: it wrapped to a negative value that then sign-extended when widened to i64.
                    auto li = std::dynamic_pointer_cast<IntegerLiteral>(left);
                    auto ri = std::dynamic_pointer_cast<IntegerLiteral>(right);
                    auto fits32 = [](int64_t v) { return v >= INT32_MIN && v <= INT32_MAX; };
                    litType = Type::createPrimitiveType(
                        (fits32(static_cast<int64_t>(li->value)) && fits32(static_cast<int64_t>(ri->value)))
                            ? Kind::Int32 : Kind::Int64);
                } else {
                    litType = leftType;
                }
                type = litType;
                if (leftTyped) leftTyped->setType(litType);
                if (rightTyped) rightTyped->setType(litType);
            } else if (isShift || (rightIsLit && !leftIsLit)) {
                // `1 << i`: an untyped integer literal on the left of a shift has the smallest-fit rootType
                // (Int8 for 1), and a shift takes its left operand's type, so the shift ran in 8 bits:
                // `1 << 8` or more is poison in LLVM (the optimizer may delete the loop exit that depends
                // on it) and `1 << 7` sign-extended to 0xFFFFFF80. Promote it to int, as C does. A preset
                // context type (`type`) already decided leftType above, so this only fires without one.
                if (isShift && leftIsLit && !type && std::dynamic_pointer_cast<IntegerLiteral>(left)) {
                    leftType = Type::createPrimitiveType(Kind::Int32);
                    if (leftTyped) leftTyped->setType(leftType);
                }
                // No context type: a narrow (8/16-bit) non-literal left operand is promoted to int first, as C
                // does, so `byte << 24` does not shift everything out of the byte.
                if (isShift && !leftIsLit) {
                    const int lw = fixedIntWidth(leftType);
                    if (lw && lw < 32) {
                        auto promoted = Type::createPrimitiveType(Kind::Int32);
                        left = std::make_shared<ASTCast>(left, promoted);
                        leftType = promoted;
                    }
                }
                type = leftType;
                if (rightIsLit) {
                    if (rightTyped) rightTyped->setType(leftType);
                } else if (!Type::isSame(rightType, leftType)) {
                    right = std::make_shared<ASTCast>(right, leftType);
                }
            } else if (leftIsLit && !rightIsLit) {
                type = rightType;
                if (leftTyped) leftTyped->setType(rightType);
            } else if (Type::isSameOrCastableTo(leftType, rightType)) {
                type = rightType;
                if (!Type::isSame(leftType, rightType)) {
                    left = std::make_shared<ASTCast>(left, rightType);
                } else {
                    if (leftTyped) leftTyped->setType(rightType);
                }
            } else if (Type::isSameOrCastableTo(rightType, leftType)) {
                type = leftType;
                if (!Type::isSame(rightType, leftType)) {
                    right = std::make_shared<ASTCast>(right, leftType);
                } else {
                    if (rightTyped) rightTyped->setType(leftType);
                }
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Check arithmetic/bitwise operand types\n"
                    "2. Add explicit casts if needed\n"
                    "3. Verify type compatibility\n"
                    "4. Left type: %s\n"
                    "5. Right type: %s",
                    leftType->toString().c_str(),
                    rightType->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Incompatible arithmetic/bitwise types: '%s' (%s) vs '%s' (%s)",
                                       left->toString().c_str(),
                                       leftType->toString().c_str(),
                                       right->toString().c_str(),
                                       rightType->toString().c_str()),
                    suggestion,
                    spanOf(left)
                );
                return nullptr;
            }
        } else if (op.isLogicalOperator()) {
            type = resolveType({ "bool" });
        } else if (op.isAssignmentOperator()) {
            type = leftType;
        } else {
            DEBUG_LOG("Unhandled binary operator type: " + getTokenTypeName(op.getType()));
            return nullptr;
        }

        if (!type || type->isInvalid()) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check operand types\n"
                "2. Verify operator is supported for these types\n"
                "3. Left type: %s\n"
                "4. Right type: %s\n"
                "5. Operator: %s",
                leftType ? leftType->toString().c_str() : "unknown",
                rightType ? rightType->toString().c_str() : "unknown",
                op.getValue().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                "Failed to infer binary expression type",
                suggestion,
                getSpan()
            );
            return nullptr;
        }

        DEBUG_LOG("Inferred binary expression type as: " + type->toString());
    }

    // Reuse the temp-scope result when the operand is untouched since it was cloned: still the same node (not
    // wrapped in an ASTCast above) and not given a type by the inference above (e.g. retyped in a comparison).
    // The original node is deliberately NOT marked as expressed/typed, so a second pass over the same AST
    // re-infers (and re-inserts casts) exactly like a first pass.
    auto typeSet = [](const decltype(leftTyped)& t) {
        return t && t->getType() && !t->getType()->isInvalid();
    };
    const bool reuseLeft = leftResult && left == leftOrig && !typeSet(leftTyped);
    const bool reuseRight = rightResult && right == rightOrig && !typeSet(rightTyped);
    std::shared_ptr<Expression> leftValue = reuseLeft ? leftResult : left->express(scope);
    std::shared_ptr<Expression> rightValue = reuseRight ? rightResult : right->express(scope);
    
    if (!leftValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check left operand expression\n"
            "2. Verify variable is initialized\n"
            "3. Add debug output for left value\n"
            "4. Left expression: %s",
            left->toString().c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Left operand evaluated to null",
            suggestion,
            spanOf(left)
        );
    }
    
    if (!rightValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check right operand expression\n"
            "2. Verify variable is initialized\n"
            "3. Add debug output for right value\n"
            "4. Right expression: %s",
            right->toString().c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Right operand evaluated to null",
            suggestion,
            spanOf(right)
        );
    }
    
    if (!leftValue || !rightValue) return nullptr;
    
    if (rightType->isNull() && leftType->isNullable()) {
        if (auto varAccess = std::dynamic_pointer_cast<VariableAccessExpression>(leftValue)) {
            varAccess->extractValue = false;
        }
    }

    if (leftType->isNull() && rightType->isNullable()) {
        if (auto varAccess = std::dynamic_pointer_cast<VariableAccessExpression>(rightValue)) {
            varAccess->extractValue = false;
        }
    }

    DEBUG_LOG("The left value is: " + leftValue->toString());
    DEBUG_LOG("The right value is: " + rightValue->toString());

    auto binaryExpr = std::make_shared<BinaryExpression>(leftValue, op, rightValue, type);
    binaryExpr->setSpan(this->getSpan());
    return binaryExpr;
}

std::shared_ptr<Expression> ASTBinaryExpression::tryCompoundOperator(SymbolTableType scope) {
    const char* base = operatorSuffix(op.getType());
    if (!base || !left || !right) return nullptr;
    const std::string suffix = std::string(base) + "=";

    // Learn the left operand's type on a clone in a temp scope (same trick as express()).
    auto tempScope = scope->createChildScope("temp");
    auto leftClone = left->clone();
    extendContextOf(leftClone);
    auto leftExpr = leftClone->express(tempScope);
    if (!leftExpr || !hasOperatorMethod(scope, leftExpr->getType(), suffix)) return nullptr;
    // `a[i] += v` where `a[i]` is `a.operator[](i)`: that call returns a copy, so `operator+=` would change a
    // temporary and silently lose the update. Use the `a[i] = a[i] + v` form (operator[]=) instead.
    if (std::dynamic_pointer_cast<IndexAccess>(left) && !std::dynamic_pointer_cast<IndexAccessExpression>(leftExpr)) return nullptr;

    auto access = std::make_shared<MemberAccess>(left, "operator" + suffix);
    access->setArguments({ right });
    access->setSpan(getSpan());
    return access->express(scope);
}

std::shared_ptr<Expression> CompoundAccessAssignment::express(SymbolTableType scope) {
    setSpan(getSpan());
    if (compound) {
        if (auto call = compound->tryCompoundOperator(scope)) return call;
    }
    return fallback ? fallback->express(scope) : nullptr;
}

bool ASTBinaryExpression::hasSideEffects() {
    return !isCompileTimeEvaluatable();
}

bool ASTBinaryExpression::isCompileTimeEvaluatable() {
    if (!left || !right) return false;
    if (left->isCompileTimeEvaluatable() && right->isCompileTimeEvaluatable()) {
        return true;
    }
    return false;
}

std::shared_ptr<Expression> ASTUnaryExpression::tryOperator(SymbolTableType scope, bool& handled) {
    handled = false;
    if (!operand) return nullptr;
    std::string name;
    switch (op.getType()) {
        case TokenTypes::LogicalNot: name = "!"; break;
        case TokenTypes::Tilde:      name = "~"; break;
        case TokenTypes::Minus:      if (position != Position::Prefix) return nullptr; name = "unary-"; break;
        case TokenTypes::Plus:       if (position != Position::Prefix) return nullptr; name = "unary+"; break;
        case TokenTypes::Increment:  name = "++"; break;     // one method serves prefix and postfix
        case TokenTypes::Decrement:  name = "--"; break;
        default: return nullptr;
    }
    if (std::dynamic_pointer_cast<Literal>(operand)) return nullptr;   // `-1`, `!true`: never a user type

    // Learn the operand's type on a clone in a temp scope (same trick as ASTBinaryExpression::express).
    auto tempScope = scope->createChildScope("temp");
    auto operandClone = operand->clone();
    extendContextOf(operandClone);
    auto operandExpr = operandClone->express(tempScope);
    if (!operandExpr || !hasOperatorMethod(scope, operandExpr->getType(), name)) return nullptr;

    handled = true;
    auto access = std::make_shared<MemberAccess>(operand, "operator" + name);
    access->setArguments({});
    access->setSpan(getSpan());
    return access->express(scope);
}

std::shared_ptr<Expression> ASTUnaryExpression::express(SymbolTableType scope) {
    // The parser does not stamp a span on unary nodes; borrow the operand's so diagnostics (and the `safe`
    // region test) have a position.
    if (!getSpan().hasPosition() && operand) setSpan(operand->getSpan());
    if (operand) {
        DEBUG_LOG("Creating a unary expression " + operand->toString());
    } else {
        std::string suggestion = "To resolve this:\n"
                               "1. Check unary operator usage\n"
                               "2. Verify operand is provided\n"
                               "3. Operator: " + op.getValue();
        console.reportError(
            Console::SYNTAX_ERROR,
            "Unary operator has no operand",
            suggestion,
            getSpan()
        );
    }

    extendContextOf(operand);

    {   // operator overloading (`can !`, `can unary-`, `can ++`, ...)
        bool handled = false;
        auto overloaded = tryOperator(scope, handled);
        if (handled) return overloaded;
    }

    // Prefix `*p` is a dereference: lower it to a DereferenceExpression (same node `*p = v` uses),
    // whose type is the pointee. The target type pushed in by an enclosing cast (`*p as T`) must
    // not be forced onto the pointer operand, so this is handled before the generic path below.
    if (operand && op.getType() == TokenTypes::Multiply && position == Position::Prefix) {
        auto pointerValue = operand->express(scope);
        if (!pointerValue) {
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate unary operand",
                "The operand of '*' could not be evaluated: " + operand->toString(),
                operand->getSpan()
            );
            return nullptr;
        }
        auto pointerType = pointerValue->getType();
        if (!pointerType || !pointerType->isPointer()) {
            console.reportError(
                Console::TYPE_ERROR,
                "Cannot dereference non-pointer type '" + (pointerType ? pointerType->toString() : std::string("<none>")) + "'",
                "Apply '*' to a pointer value, or use '&' to take an address first.",
                getSpan()
            );
            return nullptr;
        }
        auto pointeeType = pointerType->getPointeeType();
        auto deref = std::make_shared<DereferenceExpression>(pointerValue, nullptr, pointeeType);
        deref->setSpan(this->getSpan());
        return deref;
    }

    std::shared_ptr<Expression> operandValue;

    if (auto stmt = std::dynamic_pointer_cast<TypedStatement>(operand)) {
        if (type) {
            stmt->setType(type);
            operandValue = operand->express(scope);
        } else {
            operandValue = operand->express(scope);
            // Read the type from the *result*, not the AST node. Some
            // operand types (MemberAccess, Call, IndexAccess) return an
            // expression from express() without setting the AST node's own
            // type field. Reading stmt->getType() therefore yields null and
            // propagates a typeless UnaryExpression.
            if (operandValue && operandValue->getType()) {
                if (op.getType() == TokenTypes::LogicalNot) {
                    // `!x` is always Bool, regardless of x's type.
                    setType(resolveType({ "bool" }));
                } else {
                    setType(operandValue->getType());
                }
            }
        }
    }

    if (!operandValue) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check operand expression validity\n"
            "2. Verify variable is initialized\n"
            "3. Add debug output for operand\n"
            "4. Operand: %s",
            operand ? operand->toString().c_str() : "null"
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate unary operand",
            suggestion,
            operand ? operand->getSpan() : getSpan()
        );
        return nullptr;   // a UnaryExpression with no operand crashes in codegen
    }

    bool isPrefix = position == Position::Prefix;
    auto unaryExpr = std::make_shared<UnaryExpression>(op, operandValue, type, isPrefix);
    unaryExpr->setSpan(this->getSpan());
    return unaryExpr;
}

} // namespace Omniscript