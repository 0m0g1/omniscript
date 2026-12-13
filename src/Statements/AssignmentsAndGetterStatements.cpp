// AssignmentsAndGetterStatements.cpp (v51: interface upcast of a variable decided from the variable's own type)
#include <algorithm>
#include <cstdio>
#include <unordered_map>
#include <vector>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/SafeRanges.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/CallableStatement.h>      // Call (used to build default struct instances)

#include <omniscript/Expressions/GetterExpressions.h>
#include <omniscript/Expressions/EntityExpressions.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>      // StructExpression, InstanceExpression
#include <omniscript/Expressions/CallableExpression.h>    // CallExpression
#include <omniscript/Expressions/FunctionExpression.h>
#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Expressions/CastExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

namespace Omniscript {

std::string findStaticFieldOwner(SymbolTableType scope, const std::string& member);   // PrototypeStatements.cpp
bool checkClassMemberAccess(SymbolTableType scope, const std::string& ownerClass, const std::string& member, const FileSpan& span);

std::string canonicalTypeName(const std::string& name);   // defined elsewhere (see CallStatement.cpp)

// C2b (ParseObjects.cpp)
bool isInterfaceName(const std::string& n);
bool typePromisesInterface(const std::string& type, const std::string& iface);

namespace {
// `I*` where I is a declared interface.
bool isInterfacePointerType(const std::shared_ptr<Type>& t) {
    if (!t || !t->isPointer()) return false;
    auto u = std::dynamic_pointer_cast<UserDefinedType>(t->getPointeeType());
    return u && isInterfaceName(u->name);
}
// `T*` to `I*` where T promises I (`T can I`): converted without `as`.
bool isInterfaceUpcastPtr(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to || !from->isPointer() || !to->isPointer()) return false;
    auto f = std::dynamic_pointer_cast<UserDefinedType>(from->getPointeeType());
    auto t = std::dynamic_pointer_cast<UserDefinedType>(to->getPointeeType());
    return f && t && f->name != t->name && isInterfaceName(t->name) && !isInterfaceName(f->name) &&
           typePromisesInterface(f->name, t->name);
}
// v50: an initializer that is not a null literal must keep its OWN type when the declared type is `I*`,
// otherwise the declared `* Shape` is stamped onto a variable (`let s: Shape* = c;`) and the upcast check
// below sees `* Shape` vs `* Shape` (no CastExpression, raw Circle* reaches the fat slot).
bool keepsOwnTypeForUpcast(const std::shared_ptr<Statement>& v) {
    if (!v) return false;
    if (std::dynamic_pointer_cast<Null>(v) || std::dynamic_pointer_cast<Nullptr>(v)) return false;
    return v->toString() != "NullLiteralStatement";
}
} // namespace

// ---- "used before declared" detection ----------------------------------------------------------------
// Expression passes run top to bottom, so when a name is looked up its LATER declaration has not been
// expressed yet and is invisible to the symbol table. The parser therefore reports every `let`/`const`
// declaration here as it parses it; GetVariable / AssignVariable use the list to tell "declared further
// down" apart from "never declared".
namespace {
// ---- implicit narrowing warning (BUG-004/005) ---------------------------------------------------------

// Inside `safe { }` / `safe function`, a narrowing or constant-wrap diagnostic is an error instead of a warning.
void reportNarrowing(const std::string& message, const FileSpan& span) {
    if (SafeRegions::contains(span)) {
        console.reportError(Console::TYPE_ERROR, message,
            "To resolve this:\n1. Write an explicit cast (`as T`) or use a type that holds the value\n"
            "2. This is an error inside `safe`; outside it the same code only warns",
            span);
    } else {
        console.reportWarning(message, span);
    }
}
int integerBitsOf(const std::shared_ptr<Type>& t) {
    if (!t || !t->isInteger()) return 0;
    for (int w : {8, 16, 32, 64, 128}) if (t->isInteger(w)) return w;
    return t->getKind() == Kind::Size_t ? 64 : 0;
}
int floatBitsOf(const std::shared_ptr<Type>& t) {
    if (!t) return 0;
    switch (t->getKind()) {
        case Kind::Half: return 16;
        case Kind::Float: return 32;
        case Kind::Double: return 64;
        default: return 0;
    }
}
// Warns when `value` is converted implicitly to a type that cannot hold all of `from`: a narrower integer, a
// narrower float, or a float stored into an integer. Literals (they are retyped to the target) and explicit
// `as` casts are not reported.
// The type an initializer really has. A declared-type `let c: i32 = big;` pre-sets the declared type on the
// variable read, so the expression reports i32; the variable's own type sits on VariableAccessExpression::value.
std::shared_ptr<Type> naturalTypeOf(const std::shared_ptr<Expression>& e) {
    if (!e) return nullptr;
    if (auto va = std::dynamic_pointer_cast<VariableAccessExpression>(e)) {
        if (va->value && va->value->getType()) return va->value->getType();
    }
    return e->getType();
}
void warnIfNarrowing(const std::shared_ptr<Statement>& value, const std::shared_ptr<Type>& from,
                     const std::shared_ptr<Type>& to, const std::string& name, const FileSpan& span) {
    if (!value || !from || !to) return;
    if (std::dynamic_pointer_cast<Literal>(value) || std::dynamic_pointer_cast<ASTCast>(value)) return;
    const int fi = integerBitsOf(from), ti = integerBitsOf(to);
    const int ff = floatBitsOf(from), tf = floatBitsOf(to);
    const bool narrowing = (fi && ti && fi > ti) || (ff && tf && ff > tf) || (ff && ti);
    if (!narrowing) {
        // Same width, different signedness (`let i: int = u;` with u: u32): no bits are lost but the value changes
        // for anything above the signed maximum (4000000000 becomes -294967296).
        auto isUnsignedKind = [](const std::shared_ptr<Type>& t) {
            switch (t->getKind()) {
                case Kind::UInt8: case Kind::UInt16: case Kind::UInt32: case Kind::UInt64: return true;
                default: return false;
            }
        };
        if (fi && ti && fi == ti && isUnsignedKind(from) != isUnsignedKind(to)) {
            reportNarrowing(
                "Implicit conversion of '" + name + "' from '" + from->toString() + "' to '" + to->toString() +
                "' changes the sign and may change the value; write `as " + to->toString() + "` if this is intended",
                span);
        }
        return;
    }
    reportNarrowing(
        "Implicit narrowing of '" + name + "' from '" + from->toString() + "' to '" + to->toString() +
        "' may lose data; write `as " + to->toString() + "` if this is intended",
        span);
}

// ---- constant expressions that wrap in the declared type ----------------------------------------------
// `let f: i8 = 100 + 100;` has no literal to warn about, but the folded value 200 does not fit in 'Int8'.
// Only + - * & | ^ << over integer literals (and a unary minus) are folded; anything else is left alone.
bool foldIntegerConstant(const std::shared_ptr<Statement>& s, int64_t& out, int depth = 0) {
    if (!s || depth > 16) return false;
    if (auto lit = std::dynamic_pointer_cast<IntegerLiteral>(s)) {
        out = static_cast<int64_t>(lit->value);
        return true;
    }
    if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(s)) {
        int64_t v = 0;
        if (un->getPosition() == ASTUnaryExpression::Position::Prefix &&
            un->getOperator().getType() == TokenTypes::Minus && foldIntegerConstant(un->getOperand(), v, depth + 1)) {
            out = -v;
            return true;
        }
        return false;
    }
    if (auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(s)) {
        int64_t a = 0, b = 0;
        if (!foldIntegerConstant(bin->getLeft(), a, depth + 1) || !foldIntegerConstant(bin->getRight(), b, depth + 1)) return false;
        switch (bin->getOperator().getType()) {
            case TokenTypes::Plus:       out = a + b; return true;
            case TokenTypes::Minus:      out = a - b; return true;
            case TokenTypes::Multiply:   out = a * b; return true;
            case TokenTypes::BitwiseAnd: out = a & b; return true;
            case TokenTypes::BitwiseOr:  out = a | b; return true;
            case TokenTypes::BitwiseXor: out = a ^ b; return true;
            case TokenTypes::ShiftLeft:
                if (b < 0 || b > 62) return false;
                out = static_cast<int64_t>(static_cast<uint64_t>(a) << b);
                return true;
            default: return false;
        }
    }
    return false;
}

void warnIfConstantWraps(const std::shared_ptr<Statement>& value, const std::shared_ptr<Type>& to, const FileSpan& span) {
    if (!value || !to || !to->isInteger()) return;
    if (std::dynamic_pointer_cast<Literal>(value)) return;   // a plain literal has its own warning
    const int bits = integerBitsOf(to);
    if (bits == 0 || bits >= 64) return;
    int64_t v = 0;
    if (!foldIntegerConstant(value, v)) return;
    bool isUnsigned = false;
    switch (to->getKind()) {
        case Kind::UInt8: case Kind::UInt16: case Kind::UInt32: case Kind::UInt64: isUnsigned = true; break;
        default: break;
    }
    const int64_t lo = isUnsigned ? 0 : -(int64_t(1) << (bits - 1));
    const int64_t hi = isUnsigned ? (int64_t(1) << bits) - 1 : (int64_t(1) << (bits - 1)) - 1;
    if (v >= lo && v <= hi) return;
    int64_t wrapped = v & ((int64_t(1) << bits) - 1);
    if (!isUnsigned && wrapped > hi) wrapped -= (int64_t(1) << bits);
    reportNarrowing(
        "Constant expression evaluates to " + std::to_string(v) + ", which does not fit in '" + to->toString() +
        "' (range " + std::to_string(lo) + " to " + std::to_string(hi) + "); it wraps to " + std::to_string(wrapped),
        span);
}

struct DeclarationSite { std::string filePath; size_t line; size_t col; };
std::unordered_map<std::string, std::vector<DeclarationSite>>& declarationSites() {
    static std::unordered_map<std::string, std::vector<DeclarationSite>> sites;
    return sites;
}

// The first declaration of `name` in the same file that comes after the use at `use`, if any.
const DeclarationSite* declaredAfter(const std::string& name, const FileSpan& use) {
    auto it = declarationSites().find(name);
    if (it == declarationSites().end()) return nullptr;
    const DeclarationSite* best = nullptr;
    for (const auto& d : it->second) {
        if (d.filePath != use.start.filePath) continue;
        const bool after = d.line > (size_t)use.start.line ||
                           (d.line == (size_t)use.start.line && d.col > (size_t)use.start.col);
        if (!after) continue;
        if (!best || d.line < best->line || (d.line == best->line && d.col < best->col)) best = &d;
    }
    return best;
}

std::string declaredLaterMessage(const std::string& name, const DeclarationSite& d) {
    return "Variable '" + name + "' is used before it is declared (it is declared later, at line " +
           std::to_string(d.line) + ")";
}
std::string declaredLaterSuggestion(const std::string& name, const DeclarationSite& d) {
    return "To resolve this:\n"
           "1. Declare '" + name + "' first (move the declaration from line " + std::to_string(d.line) +
           " above this use)\n"
           "2. Variables must be declared before they are used";
}
} // namespace

// (scope, name) -> the statement that declared it (see AssignVariable::express). Parameters are recorded with
// parameterMarker() by FunctionDeclaration, so `let n` over a parameter `n` is reported as a redeclaration.
static std::unordered_map<const void*, std::unordered_map<std::string, const void*>>& declaredByMap() {
    static std::unordered_map<const void*, std::unordered_map<std::string, const void*>> m;
    return m;
}
static const void* parameterMarker() { static const char marker = 0; return &marker; }
void noteParameterDeclaration(const void* scope, const std::string& name) {
    declaredByMap()[scope][name] = parameterMarker();
}

// Called by the parser for every variable/constant declaration it parses.
void noteVariableDeclaration(const std::string& name, const FileSpan& at) {
    if (name.empty()) return;
    declarationSites()[name].push_back({at.start.filePath, (size_t)at.start.line, (size_t)at.start.col});
}

std::shared_ptr<Expression> AddressOf::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    std::shared_ptr<Expression> referent = scope->get(name); // non-throwing: missing/overloaded names are handled below

    DEBUG_LOG("Getting the address of '" + name + "'.");
    
    if (!scope->exists(name)) {
        std::string suggestion = "To resolve this:\n"
                               "1. Check spelling of '" + name + "'\n"
                               "2. Verify variable is declared before use\n"
                               "3. Check scope visibility rules";
        console.reportError(
            Console::TYPE_ERROR,
            "Symbol '" + name + "' was not found in the scope",
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    
    if (!referent) {
        auto overloads = scope->getOverloads(name);
        if (overloads.empty()) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Check function '" + name + "' exists\n"
                                   "2. Verify proper function declaration\n"
                                   "3. Check namespace/import requirements";
            console.reportError(
                Console::TYPE_ERROR,
                "No valid referent found for '" + name + "'",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        
        referent = overloads[0];
        auto mangledName = std::dynamic_pointer_cast<FunctionExpression>(referent)->mangledName;
        if (SafeRegions::checkEverything()) SafeRanges::noteEscape(mangledName);   // address taken
        DEBUG_LOG("Mangled name '" + mangledName + "'.");

        if (!type) {
            setType(Type::createPointerType(referent->getType()));
            setRootType(Type::createPointerType(referent->getType()));
        }

        auto addrOf = std::make_shared<AddressOfExpression>(mangledName, referent);
        addrOf->setSpan(this->getSpan());
        return addrOf;       
    }

    if (!type) {
        setType(Type::createPointerType(referent->getType()));
        setRootType(Type::createPointerType(referent->getType()));
    }

    auto addrOf = std::make_shared<AddressOfExpression>(scope->resolveName(name), referent);
    addrOf->setSpan(this->getSpan());
    return addrOf;
}

std::shared_ptr<Expression> ReferenceTo::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    
    if (name.empty() && !referent) {
        console.reportError(
            Console::SYNTAX_ERROR,
            "Invalid reference declaration",
            "References must be initialized with a valid target",
            getSpan()
        );
        return nullptr;
    }
    
    if (referent) {
        DEBUG_LOG("Getting a reference to '" + referent->toString() + "'.");
        auto referentExpr = referent->express(scope);
        if (!referentExpr) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Check referent expression validity\n"
                                   "2. Verify referent is not null\n"
                                   "3. Add debug output for referent";
            console.reportError(
                Console::TYPE_ERROR,
                "Error getting referent '" + referent->toString() + "'",
                suggestion,
                referent->getSpan()
            );
            return nullptr;
        }
        // A caller (e.g. member-call `this` on a `Stats?` variable) may have pre-set a pointer to the
        // *wrapped* type. Keep it when the referent is a Nullable<T> and the pre-set pointee is T;
        // otherwise this would be recomputed as `* Stats?` and fail to bind to a `* Stats` parameter.
        std::shared_ptr<Type> refType;
        if (auto nullable = std::dynamic_pointer_cast<NullableType>(referentExpr->getType())) {
            if (nullable->innerType && type && type->isPointer()) {
                auto pointee = type->getBasePointeeType();
                if (pointee && pointee->toString() == nullable->innerType->toString()) {
                    refType = type;
                }
            }
        }
        // A `T&` referent already is the address of its T: yield it as `T*` instead of a `* &T` slot address.
        if (referentExpr->getType() && referentExpr->getType()->isReference() && referentExpr->getType()->getReferencedType()) {
            auto ptrType = Type::createPointerType(referentExpr->getType()->getReferencedType());
            setType(ptrType);
            setRootType(ptrType);
            referentExpr->type = ptrType;
            return referentExpr;
        }
        setType(refType ? refType : Type::createPointerType(referentExpr->getType()));
        setRootType(type);
        std::string referenceName = name;
        if (!name.empty()) {
            if (auto access = std::dynamic_pointer_cast<VariableAccessExpression>(referentExpr)) {
                referenceName = access->variableName;
            }
        }
        auto ref = std::make_shared<ReferenceExpression>(referenceName, referentExpr);
        ref->type = type;
        ref->setSpan(this->getSpan());
        return ref;
    }
    
    DEBUG_LOG("Getting a reference to '" + name + "'.");
    if (!scope->exists(name)) {
        std::string suggestion = "To resolve this:\n"
                               "1. Check spelling of '" + name + "'\n"
                               "2. Verify variable exists in scope\n"
                               "3. Check declaration order";
        console.reportError(
            Console::TYPE_ERROR,
            "Symbol '" + name + "' was not found in the scope",
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    
    auto variable = scope->getValue(name);

    // `&functionName`: functions live in the overload table, not the value table, so getValue()
    // is null for them. Produce a function-pointer reference instead of failing.
    if (!variable) {
        auto overloads = scope->getOverloads(name);
        if (!overloads.empty()) {
            auto funcRef = overloads[0];
            auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(funcRef);
            const std::string refName = (funcExpr && !funcExpr->mangledName.empty()) ? funcExpr->mangledName : name;
            if (SafeRegions::checkEverything() && funcExpr) SafeRanges::noteEscape(funcExpr->mangledName);   // address taken
            DEBUG_LOG("Reference to function '" + name + "' resolved as '" + refName + "'.");

            setType(Type::createPointerType(funcRef->getType()));
            setRootType(type);
            auto fref = std::make_shared<ReferenceExpression>(refName, funcRef);
            fref->type = type;
            fref->setSpan(this->getSpan());
            return fref;
        }
    }
    if (!variable) {
        std::string suggestion = "To resolve this:\n"
                               "1. Check variable initialization\n"
                               "2. Verify scope rules\n"
                               "3. For functions, check overloads";
        console.reportError(
            Console::TYPE_ERROR,
            "Invalid reference target '" + name + "'",
            suggestion,
            getSpan()
        );
        return nullptr;
    }

    // `&r` / implicit `this` for a `T&` variable: a reference already holds the address of its referent, so the
    // result is that stored address typed `T*` (taking the slot's address would give a bogus `* &T`).
    if (variable->getType() && variable->getType()->isReference() && variable->getType()->getReferencedType()) {
        auto ptrType = Type::createPointerType(variable->getType()->getReferencedType());
        setType(ptrType);
        setRootType(ptrType);
        auto load = std::make_shared<VariableAccessExpression>(scope->resolveName(name), ptrType);
        load->value = variable;
        load->setSpan(this->getSpan());
        return load;
    }

    setType(Type::createPointerType(variable->getType()));
    setRootType(type);
    auto ref = std::make_shared<ReferenceExpression>(scope->resolveName(name), variable);
    ref->type = type;
    ref->setSpan(this->getSpan());
    return ref;
}

bool isEnumMemberConstant(const Expression* expr);   // EntityStatements.cpp

std::shared_ptr<Expression> GetVariable::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("Getting symbol '" + name + "'.");
    DEBUG_LOG(getContextAsString());

    std::shared_ptr<Expression> expr = scope->get(name);
    std::string resolvedName = name;

    if (!expr) {
        std::string qualifiedName;
        for (size_t i = 0; i < accessContext.size(); ++i) {
            if (!qualifiedName.empty()) qualifiedName += ".";
            qualifiedName += accessContext[i];

            std::string fullCalleeName = qualifiedName + "." + name;
            expr = scope->get(fullCalleeName);
            DEBUG_LOG("[Call] Attempting overload resolution for '" + fullCalleeName + "'");
            if (expr) {
                resolvedName = fullCalleeName;
                break;
            }
        }
    }

    if (!expr) {
        auto overloads = scope->getOverloads(name);
        if (!overloads.empty()) {
            // An import also registers its functions under their bare names in the importing scope, so a bare
            // `hit` can hold `L.hit` ahead of the importer's own `hit`. Used as a value (`hit as void*`) there is
            // no argument list to choose by, so prefer the overload declared under exactly this name.
            size_t pick = 0;
            if (overloads.size() > 1) {
                for (size_t i = 0; i < overloads.size(); ++i) {
                    auto candidate = std::dynamic_pointer_cast<FunctionExpression>(overloads[i]);
                    if (candidate && candidate->mangledName.rfind(name + "(", 0) == 0) { pick = i; break; }
                }
            }
            expr = overloads[pick];
            auto func = std::dynamic_pointer_cast<FunctionExpression>(expr);
            resolvedName = func->mangledName;
            if (SafeRegions::checkEverything()) SafeRanges::noteEscape(func->mangledName);   // used as a value
        }
    }

    // A bare static field of the enclosing class (or a base) inside its own code: `count` means `Class.count`.
    if (!expr) {
        const std::string staticOwner = findStaticFieldOwner(scope, name);
        if (!staticOwner.empty()) {
            if (!checkClassMemberAccess(scope, staticOwner, name, getSpan())) return nullptr;
            resolvedName = staticOwner + "." + name;
            expr = scope->get(resolvedName);
        }
    }

    if (!expr) {
        if (const DeclarationSite* later = declaredAfter(name, getSpan())) {
            console.reportError(Console::TYPE_ERROR, declaredLaterMessage(name, *later),
                                declaredLaterSuggestion(name, *later), getSpan());
            return nullptr;
        }
        std::string suggestion = "To resolve this:\n"
                               "1. Check spelling of '" + name + "'\n"
                               "2. Verify symbol is declared\n"
                               "3. Check import/namespace requirements";
        console.reportError(
            Console::TYPE_ERROR,
            "Symbol '" + name + "' could not be resolved in scope '" + scope->getName() + "'",
            suggestion,
            getSpan()
        );
        return nullptr;
    }

    DEBUG_LOG("The variable stored in scope is '" + expr->toString() + "'.");

    // A bare enumerator of a plain `enum` (`Run` for `enum Mode { Idle, Run }`) is a compile-time integer,
    // not a variable: use the value itself.
    if (isEnumMemberConstant(expr.get())) {
        return expr;
    }

    std::shared_ptr<Type> symbolType = expr->getType();

    // If the stored expression is the assignment node itself, use its declared (qualified) name.
    // The node's name can still be empty at this point (a module-level `let G: char* = ""` is stored as the
    // assignment itself); keep the name we looked it up under rather than building an access to ''.
    if (auto va = std::dynamic_pointer_cast<VariableAssignment>(expr)) {
        if (!va->getName().empty()) resolvedName = va->getName();
    }
    // A bare or imported name for a module global: emit the variable's unique name.
    {
        const auto symbol = scope->lookup(resolvedName);
        if (!symbol.irName.empty()) resolvedName = symbol.irName;
    }

    if (type) {
        if (!Type::isSameOrCastableTo(symbolType, type)) {
            if (symbolType->isNullable()) {
                if (auto varAccess = std::dynamic_pointer_cast<VariableAccessExpression>(expr)) {
                    if (!varAccess->extractValue) {
                        std::string suggestion = "To resolve this:\n"
                                               "1. Check type requirements\n"
                                               "2. Available conversions:\n"
                                               " - Explicit cast: `value as " + type->toString() + "`\n"
                                               " - Null check: `value ?? defaultValue`";
                        console.reportError(
                            Console::TYPE_ERROR,
                            "Symbol '" + resolvedName + "' is of type '" + symbolType->toString() +
                            "' which cannot be cast to '" + type->toString() + "'",
                            suggestion,
                            getSpan()
                        );
                    }
                }
            }
        } else {
            if (type->isNullable() && !symbolType->isNullable()) {
                auto val = std::make_shared<VariableAccessExpression>(resolvedName, symbolType);
                auto result = std::make_shared<NullableExpression>(val);
                result->setSpan(this->getSpan());
                return result;
            }
            DEBUG_LOG("The casted type is '" + type->toString() + "'.");
        }
    } else {
        setType(symbolType);
    }

    auto varAccess = std::make_shared<VariableAccessExpression>(resolvedName, type);
    varAccess->value = expr;
    varAccess->setSpan(this->getSpan());
    return varAccess;
}

// A struct/class declared in a module gets renamed ("String" -> "Str.String") after the parser has
// already created UserDefinedType placeholders named "String" for local declarations inside method
// bodies. Type equality is by name, so `let r: String; r.append(x)` fails to bind `this`.
// Re-point such placeholders at the name the scope now knows the type by (in place, like
// renameTypeInPlace in ModuleAndImportStatements.cpp).
std::string mangleTypeArgs(const std::vector<std::shared_ptr<Type>>& args);   // Genericinstantiator.cpp

void rebindUserTypeName(const std::shared_ptr<Type>& type, const SymbolTableType& scope) {
    if (!type) return;

    if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(type)) {
        // List<XmlNode*>: rebind the arguments and keep the "<template>_<args>" name in step.
        const std::string oldSuffix = udt->typeArgs.empty() ? std::string() : "_" + mangleTypeArgs(udt->typeArgs);
        for (auto& arg : udt->typeArgs) rebindUserTypeName(arg, scope);
        if (!oldSuffix.empty()) {
            const std::string newSuffix = "_" + mangleTypeArgs(udt->typeArgs);
            if (newSuffix != oldSuffix && udt->name.size() > oldSuffix.size() &&
                udt->name.compare(udt->name.size() - oldSuffix.size(), oldSuffix.size(), oldSuffix) == 0) {
                udt->name = udt->name.substr(0, udt->name.size() - oldSuffix.size()) + newSuffix;
            }
        }
        auto resolved = scope->getType(udt->name);
        if (resolved && resolved != type) {
            const std::string full = resolved->getName();
            if (!full.empty() && full != udt->name) {
                udt->name = full;
            }
        }
        return;
    }
    if (type->isPointer()) {
        rebindUserTypeName(type->getPointeeType(), scope);
        return;
    }
    if (type->isReference()) {
        rebindUserTypeName(type->getReferencedType(), scope);
        return;
    }
    if (type->isNullable()) {
        if (auto nullable = std::dynamic_pointer_cast<NullableType>(type)) {
            rebindUserTypeName(nullable->innerType, scope);
        }
        return;
    }
}

// `let x: T;` (a typed declaration with no initializer) of a plain struct T must start from the field
// defaults declared in the struct body, exactly like `let x = T{};` does. Expressing the implicit null
// initializer would give an all-zero value and silently drop every non-zero default (e.g.
// `maxDt: double = 0.04`).
//
// Returns nullptr when this does not apply (not a struct, struct with a constructor, class, unresolved
// name); the caller then keeps the old zero-initialised behaviour.
static std::shared_ptr<Expression> buildDefaultStructInstance(
    const std::shared_ptr<Type>& type, const std::string& variable, SymbolTableType scope,
    const FileSpan& at = FileSpan()) {
    if (!type || type->isPointer() || type->isNullable() || type->isFunction()) return nullptr;

    auto udt = std::dynamic_pointer_cast<UserDefinedType>(type);
    if (!udt) return nullptr;     // primitives, arrays (`Char[32]`), ...
    const std::string typeName = udt->name;

    // Find the symbol the type name denotes, trying the same spellings Call::express falls back to
    // (alias-qualified "Str.String", canonical name, bare name after the last dot).
    std::vector<std::string> candidates{typeName};
    const std::string canon = canonicalTypeName(typeName);
    if (canon != typeName) candidates.push_back(canon);
    const size_t dot = typeName.rfind('.');
    if (dot != std::string::npos) candidates.push_back(typeName.substr(dot + 1));

    bool isStruct = false;
    for (const auto& c : candidates) {
        auto sym = scope->get(c);
        if (std::dynamic_pointer_cast<ClassExpression>(sym)) return nullptr;     // classes: unchanged
        if (std::dynamic_pointer_cast<StructExpression>(sym)) { isStruct = true; break; }
    }
    if (!isStruct) return nullptr;

    // A type with a constructor is initialised by that constructor, not by plain defaults.
    for (const auto& c : candidates) {
        if (!scope->getOverloads(c + ".constructor").empty()) {
            DEBUG_LOG("[Assign] '" + variable + "': '" + c + "' has a constructor, skipping field defaults.");
            return nullptr;
        }
    }

    // Same route as ObjectConstructorStatement::express with no arguments: a Call with no arguments
    // yields a CallExpression whose members carry every field's default value.
    std::vector<std::shared_ptr<Statement>> noArgs;
    // The call is generated, so give it the declaration's position: an error from it then points at the `let`.
    auto generatedCall = std::make_shared<Call>(typeName, noArgs);
    generatedCall->setSpan(at);
    auto call = std::dynamic_pointer_cast<CallExpression>(generatedCall->express(scope));
    if (!call) {
        DEBUG_LOG("[Assign] '" + variable + "': could not build default instance of '" + typeName + "'.");
        return nullptr;
    }

    auto instance = std::make_shared<InstanceExpression>(typeName, variable, call->members);
    instance->instanceType = type;
    instance->type = type;
    DEBUG_LOG("[Assign] '" + variable + "' of struct '" + typeName + "' initialised from field defaults (" +
              std::to_string(call->members.size()) + " members).");
    return instance;
}

// Inside `safe`, a statement match over an enum must name every member or have `_`. The enum is taken from the
// qualified patterns (`Color.Red`), because an enum-typed parameter does not keep its enum's name as its type.
static void checkSafeMatch(const SafeRegions::MatchInfo& info, SymbolTableType scope) {
    const bool strict = SafeRegions::contains(info.span);
    if (info.hasDefault || !(strict || SafeRegions::linting(info.span))) return;

    std::shared_ptr<EnumExpression> enumExpr;
    for (const auto& pattern : info.patterns) {
        const size_t dot = pattern.rfind('.');
        if (dot == std::string::npos) continue;
        enumExpr = std::dynamic_pointer_cast<EnumExpression>(scope->get(pattern.substr(0, dot)));
        if (enumExpr) break;
    }
    if (!enumExpr) return;

    std::vector<int> covered;
    for (const auto& pattern : info.patterns) {
        const size_t dot = pattern.rfind('.');
        const std::string member = dot == std::string::npos ? pattern : pattern.substr(dot + 1);
        auto it = enumExpr->enumerators.find(member);
        if (it != enumExpr->enumerators.end()) covered.push_back(it->second);
    }

    // (value, name), then sorted, so the message does not depend on unordered_map order.
    std::vector<std::pair<int, std::string>> missing;
    for (const auto& entry : enumExpr->enumerators) {
        bool found = false;
        for (int value : covered) if (value == entry.second) { found = true; break; }
        if (!found) missing.emplace_back(entry.second, entry.first);
    }
    if (missing.empty()) return;
    std::sort(missing.begin(), missing.end());

    std::string names;
    for (const auto& m : missing) names += (names.empty() ? "" : ", ") + m.second;
    if (!strict) {
        console.reportSafety(false, "match is missing a case: " + names,
            "Add an arm for each missing member, or a `_ => ...` arm", info.span);
        return;
    }
    console.reportError(Console::TYPE_ERROR, "match is not exhaustive: missing " + names,
        "To resolve this:\n1. Add an arm for each missing member\n2. Or add a `_ => ...` arm",
        info.span);
}

std::shared_ptr<Expression> AssignVariable::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    if (const auto* matchInfo = SafeRegions::findMatch(variable)) checkSafeMatch(*matchInfo, scope);

    // --safety-check: remember `let` values inside counted loops, forget reassigned ones (SafeRanges.h).
    if (SafeRegions::checkEverything() && isReassign) SafeRanges::noteAssigned(variable);   // a parameter stops coming from the caller
    if (SafeRegions::checkEverything() && SafeRanges::active()) {
        if (isReassign) SafeRanges::reassign(variable);
        else SafeRanges::declare(variable, value);
    }

    // `count = v;` inside a class's code where `count` is a static field: assign "Owner.count" instead.
    if (isReassign && !scope->exists(variable)) {
        const std::string staticOwner = findStaticFieldOwner(scope, variable);
        if (!staticOwner.empty()) {
            if (!checkClassMemberAccess(scope, staticOwner, variable, getSpan())) return nullptr;
            const std::string full = staticOwner + "." + variable;
            std::shared_ptr<Type> existingType;
            if (auto existing = scope->get(full)) existingType = existing->getType();
            auto qualified = std::make_shared<AssignVariable>(full, existingType, value, /*isReassign=*/true);
            qualified->setSpan(this->getSpan());
            return qualified->express(scope);
        }
    }

    // `a += b` where a's type defines `can +=`: call it directly instead of `a = a + b` (which would build a new
    // value and bitwise-assign it over a destructor-owning struct).
    if (isReassign) {
        if (auto compound = std::dynamic_pointer_cast<ASTBinaryExpression>(value)) {
            if (compound->fromCompound) {
                if (auto call = compound->tryCompoundOperator(scope)) return call;
            }
        }
        // `a++;` / `a--;` arrive as a reassignment of `a` from a postfix unary on `a` itself: call `can ++` / `can --`
        // directly. (`x = -a` is NOT this case: the operand must be the variable being assigned.)
        if (auto unary = std::dynamic_pointer_cast<ASTUnaryExpression>(value)) {
            const TokenTypes ut = unary->getOperator().getType();
            auto operandVar = std::dynamic_pointer_cast<GetVariable>(unary->getOperand());
            if ((ut == TokenTypes::Increment || ut == TokenTypes::Decrement) && operandVar && operandVar->getName() == variable) {
                bool handled = false;
                auto call = unary->tryOperator(scope, handled);
                if (handled) return call;
                // As a statement `a++;` is `a = a++`. A postfix unary yields the OLD value, which this assignment
                // would store straight back, so use the prefix form (new value) here. The unary itself also stores.
                if (unary->getPosition() == ASTUnaryExpression::Position::Postfix) {
                    auto prefixForm = std::make_shared<ASTUnaryExpression>(ut, unary->getOperand(),
                                                                            ASTUnaryExpression::Position::Prefix);
                    prefixForm->setSpan(unary->getSpan());
                    value = prefixForm;
                }
            }
        }
    }
    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            if (!type) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Check type spelling\n"
                                       "2. Verify type is imported\n"
                                       "3. Check namespace requirements";
                console.reportError(
                    Console::TYPE_ERROR,
                    "Type '" + unresolved->joinedTypeString + "' does not exist in scope '" + scope->getName() + "'",
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }
    }

    // `let c: Color` where Color is an enum: an enum is an alias of its integer type.
    if (type) {
        if (auto enumExpr = std::dynamic_pointer_cast<EnumExpression>(scope->get(type->getName()))) {
            if (enumExpr->underlyingType) {
                type = enumExpr->underlyingType;
                rootType = type;
            }
        }
    }

    rebindUserTypeName(type, scope);

    // Rule 3: no volatile declarations inside `safe` (`let x: volatile T`, `let p: volatile T*`).
    if (!isReassign) {
        auto pointer = std::dynamic_pointer_cast<PointerType>(type);
        if ((isVolatile || (pointer && pointer->isVolatile)) && SafeRegions::contains(getSpan())) {
            console.reportError(Console::TYPE_ERROR, "'volatile' is not allowed inside `safe`",
                "To resolve this:\n1. Move the hardware access into a function that is not safe and call it",
                getSpan());
        }
    }

    DEBUG_LOG("Assigning variable " + variable + (type? " of type " + type->toString() : ""));

    std::shared_ptr<Expression> result;

    // Reassigning a module global: remember its unique name BEFORE the scope entry is rewritten.
    const std::string irName = isReassign ? scope->lookup(variable).irName : std::string();
    const std::string emittedName = irName.empty() ? variable : irName;

    // When a typed declaration fails (bad initializer, type mismatch), still declare the variable with
    // its annotated type. Otherwise every later use reports a bogus "Symbol 'x' could not be resolved"
    // and the one real error drowns in follow-on noise. Reassignments are left alone (already declared).
    auto declareAfterFailure = [&]() {
        if (isReassign || !type) return;
        auto placeholder = std::make_shared<NullExpression>(type);
        if (isConstant) {
            scope->setConstant(variable, placeholder);
        } else {
            scope->setVariable(variable, placeholder);
        }
    };

    // Declaring a name that THIS scope already holds, from a different `let`/`const`, is an error (shadowing in an
    // inner scope stays legal: only the current scope's own table is looked at). Each declaration records itself per
    // (scope, name); the same statement expressed again in the same scope (re-expression) is not a redeclaration, and
    // a name with no recorded declaring statement (a parameter, a library symbol) is left alone.
    if (!isReassign && !isGlobal && !isExtern) {
        auto& byName = declaredByMap()[static_cast<const void*>(scope.get())];
        auto previous = byName.find(variable);
        if (previous != byName.end() && previous->second != static_cast<const void*>(this) &&
            scope->getLocalSymbol(variable)) {
            const bool isParameter = previous->second == parameterMarker();
            console.reportError(Console::TYPE_ERROR,
                                "Variable '" + variable + "' is already declared in this scope" +
                                    (isParameter ? " (as a parameter)" : ""),
                                "To resolve this:\n1. Use a different name\n2. Assign to the existing variable without 'let'\n"
                                "3. Put the new declaration in its own block { }",
                                getSpan());
            return nullptr;
        }
        byName[variable] = static_cast<const void*>(this);
    }

    if (isReassign && !scope->exists(variable)) {
        if (const DeclarationSite* later = declaredAfter(variable, getSpan())) {
            console.reportError(Console::TYPE_ERROR, declaredLaterMessage(variable, *later),
                                declaredLaterSuggestion(variable, *later), getSpan());
        } else {
        std::string suggestion = "To resolve this:\n"
                               "1. Check variable spelling\n"
                               "2. Declare variable before reassignment\n"
                               "3. Verify scope rules";
        console.reportError(
            Console::TYPE_ERROR,
            "Variable '" + variable + "' was not declared in scope '" + scope->getName() + "'",
            suggestion,
            getSpan()
        );
        }
    }

    if (value) {
        extendContextOf(value);
    }

    if (type) {
        if (type->isGeneric()) {
            auto genericVal = scope->get(type->getName());
            if (auto generic = std::dynamic_pointer_cast<TypeExpression>(genericVal)) {
                type = generic->getTypeExpression()->clone();
            }
        }

        if (value) {
            // Propagate the declared type onto the value BEFORE expressing it.
            // Without this, `let i: u64 = 1;` produces `IntegerLiteral(1)` with type
            // == nullptr, and `IntegerLiteral::express` defaults to Int32 — so any
            // literal > 2^31 silently truncates into a 4-byte value in an 8-byte slot.
            if (type && !(isInterfacePointerType(type) && keepsOwnTypeForUpcast(value))) {
                if (auto typedValue = std::dynamic_pointer_cast<TypedStatement>(value)) {
                    if (!typedValue->getType() || typedValue->getType()->isInvalid()) {
                        typedValue->setType(type);
                        typedValue->setRootType(type);
                    }
                }
            }
            // The parser turns `let x: T;` into `let x: T = <null literal>`, so a plain local struct
            // declaration arrives here rather than in the no-initializer branch below. Build the instance
            // from the field defaults instead of expressing the implicit null (which zero-initialises
            // every field). TODO: test the literal's class instead of its printed name.
            bool implicitStructDefault = false;
            if (value->toString() == "NullLiteralStatement" && !isGlobal && !isExtern && !isReassign) {
                result = buildDefaultStructInstance(type, variable, scope, getSpan());
                implicitStructDefault = (result != nullptr);
            }
            const int errorsBeforeValue = console.getErrorCount();
            if (!implicitStructDefault) {
                result = value->express(scope);
            }
            // If expressing the initializer already reported an error, a second generic one is a cascade.
            if (!result && console.getErrorCount() > errorsBeforeValue) {
                declareAfterFailure();
                return nullptr;
            }
            if (!result) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Check right-hand expression\n"
                                       "2. Verify expression validity\n"
                                       "3. Add debug output";
                console.reportError(
                    Console::TYPE_ERROR,
                    "Invalid assignment value for '" + variable + "'",
                    suggestion,
                    value->getSpan()
                );
                declareAfterFailure();
                return nullptr;
            }

            // A function-typed variable holds a function pointer, so an initializer typed
            // `* fn(...)` with the SAME signature (`nullptr`, `&callback`) is compatible with the
            // declared `fn(...)`. A null gets the declared type, like the no-initializer path below.
            bool functionPointerInit = false;
            if (type->isFunction()) {
                auto initType = result->getType();
                if (initType && initType->isPointer() && initType->getPointeeType() &&
                    initType->getPointeeType()->toString() == type->toString()) {
                    functionPointerInit = true;
                    if (std::dynamic_pointer_cast<NullExpression>(result)) {
                        result = std::make_shared<NullExpression>(type);
                    }
                }
            }

            // The initializer's type can carry the same unrenamed module placeholder (`JsonValue*`
            // from a generic's type argument) that the declared type already had rebound to
            // `Json.JsonValue*`; type equality is by name, so rebind it the same way.
            rebindUserTypeName(result->getType(), scope);

            // C2b: `let s: Shape* = &c;` (Circle promises Shape) builds the fat pointer, like `&c as Shape*`;
            // `let s: Shape* = null;` gets the declared (fat) type.
            // v51: decide from the initializer's OWN type (naturalTypeOf). If something upstream stamped the declared
            // `* Shape` onto a variable read (so result->getType() already says `* Shape`), restore the variable's own
            // type on the operand first; otherwise the cast would see `Shape*` -> `Shape*` and codegen would put a raw
            // object pointer into the fat slot.
            bool interfaceInit = false;
            {
                auto naturalInit = naturalTypeOf(result);
                if (isInterfaceUpcastPtr(naturalInit, type)) {
                    if (naturalInit && result->getType() != naturalInit) {
                        DEBUG_LOG("[Assign] '" + variable + "': restoring the operand's own type '" + naturalInit->toString() +
                                  "' before the interface upcast (it was '" + (result->getType() ? result->getType()->toString() : std::string("<none>")) + "').");
                        result->type = naturalInit;
                    }
                    auto up = std::make_shared<CastExpression>(result, type);
                    up->setSpan(getSpan());
                    result = up;
                    interfaceInit = true;
                } else if (isInterfacePointerType(type) && std::dynamic_pointer_cast<NullExpression>(result)) {
                    result = std::make_shared<NullExpression>(type);
                }
            }
            if (!functionPointerInit && !interfaceInit && !Type::isSameOrCastableTo(result->getType(), type)) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Check type requirements\n"
                                       "2. Available conversions:\n"
                                       " - Explicit cast: `value as " + type->toString() + "`";
                console.reportError(
                    Console::TYPE_ERROR,
                    "Type mismatch for variable '" + variable + "'\n"
                    "Expected: '" + type->toString() + "'\n"
                    "Got: '" + result->getType()->toString() + "'",
                    suggestion,
                    getSpan()
                );
                declareAfterFailure();
                return nullptr;
            }
        } else {
            // No initializer node at all (declarations built by the compiler rather than parsed from
            // `let x: T;`): same rule as above, a plain local struct starts from its field defaults and
            // everything else is zero-initialised.
            if (!isGlobal && !isExtern && !isReassign) {
                result = buildDefaultStructInstance(type, variable, scope, getSpan());
            }
            if (!result) {
                result = std::make_shared<NullExpression>(type);
            }
        }
    } else if (value) {
        // A reassignment has no declared type, so an untyped literal (`fy = 0.0;`) would default to
        // Double/Int32 and then fail the reassignment check against a Float/narrower variable. Give
        // the literal the variable's existing type first, exactly as the declared-type path above does
        // for `let fy: float = 0.0;`. Pointer, function and nullable variables are left alone because
        // their untyped initializers (`nullptr`, `null`, `&fn`) are already handled elsewhere.
        if (isReassign && scope->exists(variable)) {
            auto prev = scope->get(variable);
            auto prevType = prev ? prev->getType() : nullptr;
            if (prevType && !prevType->isInvalid() && !prevType->isPointer() &&
                !prevType->isFunction() && !prevType->isNullable()) {
                if (auto typedValue = std::dynamic_pointer_cast<TypedStatement>(value)) {
                    if (!typedValue->getType() || typedValue->getType()->isInvalid()) {
                        typedValue->setType(prevType);
                        typedValue->setRootType(prevType);
                    }
                }
            }
        }
        const int errorsBeforeInferred = console.getErrorCount();
        result = value->express(scope);
        if (!result && console.getErrorCount() > errorsBeforeInferred) {
            return nullptr;
        }
        if (!result) {
            console.reportError(
                Console::TYPE_ERROR,
                "Invalid inferred type for '" + variable + "'",
                "The type could not be inferred from the right-hand expression",
                value->getSpan()
            );
            return nullptr;
        }
        // An inferred type (`let v = alloc(k);`) can carry the same unrenamed module placeholder that the
        // declared-type path rebinds (`JsonValue*` vs `Json.JsonValue*`); without this a later `v.s` cannot
        // resolve the pointee as a user-defined type.
        rebindUserTypeName(result->getType(), scope);
        // An enum-typed value is its underlying integer: `let tmp = <enum var>` (the switch desugaring) must not
        // keep the enum's name as its type.
        bool enumHandled = false;
        if (result->getType()) {
            if (auto enumExpr = std::dynamic_pointer_cast<EnumExpression>(scope->get(result->getType()->getName()))) {
                if (enumExpr->underlyingType) {
                    auto cast = std::make_shared<CastExpression>(result, enumExpr->underlyingType);
                    cast->setSpan(this->getSpan());
                    result = cast;
                    enumHandled = true;
                }
            }
        }
        // An enum-typed FUNCTION PARAMETER reports its type as "type", so the name lookup above misses it.
        // Re-express the variable through ASTCast to int: the same path as `switch (o as int)`, which works.
        if (!enumHandled && std::dynamic_pointer_cast<GetVariable>(value) &&
            result->getType() && result->getType()->toString() == "type") {
            auto asInt = std::make_shared<ASTCast>(value, Type::createPrimitiveType(Kind::Int32));
            asInt->setSpan(this->getSpan());
            if (auto recast = asInt->express(scope)) result = recast;
        }
    }

    if (isReassign) {
        std::shared_ptr<Expression> prevValue = scope->get(variable);
        if (prevValue) { rebindUserTypeName(result->getType(), scope); rebindUserTypeName(prevValue->getType(), scope); }
        // C2b: `s = &c;` where s is `Shape*` and Circle promises Shape: fat-pointer upcast; `s = null` keeps the fat type.
        // v51: same rule as the declared-type `let`: decide from the initializer's own type, restoring it on the operand
        // if the declared/target type was stamped onto it.
        if (prevValue && isInterfaceUpcastPtr(naturalTypeOf(result), prevValue->getType())) {
            auto naturalNew = naturalTypeOf(result);
            if (naturalNew && result->getType() != naturalNew) result->type = naturalNew;
            auto up = std::make_shared<CastExpression>(result, prevValue->getType());
            up->setSpan(this->getSpan());
            result = up;
        } else if (prevValue && isInterfacePointerType(prevValue->getType()) &&
                   std::dynamic_pointer_cast<NullExpression>(result)) {
            result = std::make_shared<NullExpression>(prevValue->getType());
        }
        // A function-typed variable is stored as a function pointer, so `fn(...)` and `* fn(...)` with the
        // same signature are interchangeable here (e.g. `glFoo = getProc(...) as fn(u32) => void;`).
        auto sameFunctionSignature = [](const std::shared_ptr<Type>& a, const std::shared_ptr<Type>& b) {
            if (!a || !b) return false;
            auto unwrap = [](const std::shared_ptr<Type>& t) {
                return (t->isPointer() && t->getPointeeType()) ? t->getPointeeType() : t;
            };
            auto ua = unwrap(a), ub = unwrap(b);
            return ua && ub && ua->isFunction() && ub->isFunction() && ua->toString() == ub->toString();
        };
        if (prevValue && !sameFunctionSignature(result->getType(), prevValue->getType()) &&
            !Type::isSameOrCastableTo(result->getType(), prevValue->getType())) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Check type consistency\n"
                                   "2. Verify assignment compatibility\n"
                                   "3. Consider explicit cast if appropriate";
            console.reportError(
                Console::TYPE_ERROR,
                "Reassignment type mismatch for '" + variable + "'\n"
                "Original: '" + prevValue->getType()->toString() + "'\n"
                "New: '" + result->getType()->toString() + "'",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
    }

    // A reassignment must not retype the variable either: `r = GIO[o];` (u8 element) used to store the
    // u8 expression in scope, so `r` became UInt8 from there on and a later `r = this.iff & 255`
    // was rejected ("Int32 not compatible with UInt8"). Keep the variable's existing numeric type.
    if (isReassign && result && result->getType()) {
        auto prev = scope->get(variable);
        auto prevType = prev ? prev->getType() : nullptr;
        if (prevType && !isConstant &&
            (prevType->isInteger() || prevType->isFloat()) &&
            (result->getType()->isInteger() || result->getType()->isFloat()) &&
            prevType->toString() != result->getType()->toString()) {
            warnIfNarrowing(value, naturalTypeOf(result), prevType, variable, getSpan());
            auto cast = std::make_shared<CastExpression>(result, prevType);
            cast->setSpan(this->getSpan());
            result = cast;
        }
    }

    // A local `let x: int = <u8 expression>` must be an int, not a u8. The scope entry and the assignment
    // node both took the initializer's type, so later uses (`x * 16`, `x & m`, `x = ... + n`) were typed UInt8:
    // arithmetic wrapped silently, or an Int32 operand was rejected as "not compatible with UInt8".
    // Wrap the initializer in a cast to the declared scalar type so the variable carries the declared type.
    // Module-level variables keep their own path below (the IR generator converts constant initializers).
    if (type && !isReassign && !isExtern && value) {
        warnIfConstantWraps(value, type, getSpan());
    }
    if (type && !isReassign && !isGlobal && !isConstant && !isExtern && result && result->getType() &&
        (type->isInteger() || type->isFloat())) {
        warnIfNarrowing(value, naturalTypeOf(result), type, variable, getSpan());
    }
    if (type && !isReassign && !isGlobal && !isConstant && !isExtern && result && result->getType() &&
        (type->isInteger() || type->isFloat()) &&
        (result->getType()->isInteger() || result->getType()->isFloat()) &&
        type->toString() != result->getType()->toString()) {
        auto cast = std::make_shared<CastExpression>(result, type);
        cast->setSpan(this->getSpan());
        result = cast;
    }

    // `let p: volatile u32* = 0xB8000 as u32*;`: the initializer's type has no `volatile`, and the scope entry takes
    // the initializer's type, so every later access through `p` would lose the qualifier. Keep the declared pointer
    // type by wrapping the initializer in a (no-op) pointer cast to it.
    if (type && !isReassign && !isExtern && result && result->getType() && type->isPointer() && result->getType()->isPointer()) {
        auto declaredPtr = std::dynamic_pointer_cast<PointerType>(type);
        auto actualPtr = std::dynamic_pointer_cast<PointerType>(result->getType());
        // Class upcast (`let a: A* = b;` with b: B*): the variable must carry the declared base pointer type, otherwise
        // it silently keeps B* and a later `let b2: B* = a;` (a downcast) type-checks. Same pointer value, no-op cast.
        bool classUpcast = false;
        if (declaredPtr && actualPtr) {
            auto dp = std::dynamic_pointer_cast<UserDefinedType>(declaredPtr->getPointeeType());
            auto ap = std::dynamic_pointer_cast<UserDefinedType>(actualPtr->getPointeeType());
            classUpcast = dp && ap && !Type::isSame(dp, ap) && ap->derivesFrom(dp->name);
        }
        if (declaredPtr && actualPtr && ((declaredPtr->isVolatile && !actualPtr->isVolatile) || classUpcast)) {
            auto cast = std::make_shared<CastExpression>(result, type);
            cast->setSpan(this->getSpan());
            result = cast;
        }
    }

    if (isConstant) {
        scope->setConstant(variable, result);
    } else {
        scope->setVariable(variable, result);
    }
    // The entry just written (possibly in a function's scope) must keep pointing at the global.
    if (!irName.empty()) scope->setIrName(variable, irName);

    auto assignment = make_expression<VariableAssignment>(emittedName, result, isGlobal, isReassign);
    // The node above takes its type from the initializer, which drops a declared `T?`
    // (e.g. `let a: Stats? = null;` ended up as plain `Stats`). Keep the declared nullable type.
    if (type && std::dynamic_pointer_cast<NullableType>(type)) {
        assignment->type = type;
    }
    // Same problem for a declared scalar whose initializer has a different (castable) type, e.g.
    // `let PI: float = 3.14159265;` (the literal is a double). The node took the initializer's type,
    // so the module-level global was emitted as `double` while every use site treats it as `float`,
    // giving `fmul float ..., double %PI.val`. Keep the declared type; the IR generator converts the
    // constant initializer to it. Only module-level variables are changed.
    if (isGlobal && type && result && result->getType() && !type->isPointer() && !type->isFunction() &&
        !std::dynamic_pointer_cast<NullableType>(type) &&
        type->toString() != result->getType()->toString()) {
        assignment->type = type;
    }
    // `let G: char* = "";` at module level: the initializer is a string literal whose type is String (or a
    // pointer to String), and the scope entry is that literal, so every use of `G` saw a String and `G[0]`
    // yielded a String ("Expected 'Int32', Got 'String'"). A local `let l: char* = ...` keeps its declared
    // type, so only globals were affected. Pointers were excluded from the scalar rule above, so handle
    // string-literal initializers of a declared pointer here: the declared type wins, and the symbol table
    // holds the typed assignment node (GetVariable already supports that) instead of the bare literal.
    if (isGlobal && !isReassign && !isExtern && type && type->isPointer() && result && result->getType() &&
        type->toString() != result->getType()->toString()) {
        // Match by kind OR by printed name: the literal's String type may carry no bit width, in which case
        // isString(8/16/32) is false even though the type prints as `String` (seen as `* String` in the log).
        auto isStringKind = [](const std::shared_ptr<Type>& t) {
            return t && (t->isString(8) || t->isString(16) || t->isString(32) || t->toString() == "String");
        };
        auto initType = result->getType();
        const bool stringInit = isStringKind(initType) ||
            (initType->isPointer() && isStringKind(initType->getPointeeType()));
        DEBUG_LOG("Global '" + variable + "' declared '" + type->toString() + "', initializer '" +
                  initType->toString() + "', keeping declared type: " + (stringInit ? "yes" : "no"));
        if (stringInit) {
            assignment->type = type;
            if (isConstant) {
                scope->setConstant(variable, assignment);
            } else {
                scope->setVariable(variable, assignment);
            }
            if (!irName.empty()) scope->setIrName(variable, irName);
        }
    }
    // `let c: closure(int) => int = f;`: the initializer is a plain function type, but the variable holds a
    // { code, env } pair. Keep the declared closure type on the node and in the scope (so `let d = c;` and
    // `c(x)` see a closure), exactly like the declared-string-global case above.
    if (type && !isReassign && !isExtern && !isGlobal) {
        if (auto declaredFn = std::dynamic_pointer_cast<FunctionType>(type)) {
            if (declaredFn->isClosure) {
                assignment->type = type;
                if (isConstant) scope->setConstant(variable, assignment);
                else scope->setVariable(variable, assignment);
            }
        }
    }
    assignment->isStatic = isStatic;
    assignment->isGlobal = isGlobal;
    assignment->isConstant = isConstant;
    assignment->isVolatile = isVolatile;
    assignment->setSpan(this->getSpan());
    assignment->isExtern = isExtern;
    assignment->externName = assignment->getName();
    assignment->windowsDynamic  = libraryPaths.windowsDynamic;
    assignment->windowsStatic   = libraryPaths.windowsStatic;
    assignment->linuxShared     = libraryPaths.linuxShared;
    assignment->linuxStatic     = libraryPaths.linuxStatic;
    assignment->macosShared     = libraryPaths.macosShared;
    assignment->macosStatic     = libraryPaths.macosStatic;
    assignment->genericDynamic  = libraryPaths.genericDynamic;
    assignment->genericStatic   = libraryPaths.genericStatic;

    return assignment;
}

} // namespace Omniscript