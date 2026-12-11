// CallInternal.h
// Shared includes and file-local helpers for the CallStatement.cpp split.
// Private to these files: include it only from the .cpp files next to it.
#pragma once
#include <omniscript/Semantic/GenericInstantiator.h>
// CallStatement.cpp
#include <cstdio>
#include <algorithm>
#include <cctype>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Statements/StructConstructorStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Types/DerivedTypes.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/SafeRanges.h>
#include <omniscript/Expressions/CastExpression.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/CallableExpression.h>
#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Expressions/FunctionExpression.h>
#include <omniscript/Expressions/AggregateExpressions.h>
#include <omniscript/Expressions/FunctionInputExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

// IntegerLiteral / FloatLiteral (AST statements) live in the literal statements header. The first path that
// exists is used; without it the argument check below falls back to its i8 heuristic only.
#if __has_include(<omniscript/Statements/LiteralStatements.h>)
#include <omniscript/Statements/LiteralStatements.h>
#define OS_HAS_LITERAL_STATEMENTS 1
#elif __has_include(<omniscript/Statements/LiteralStatement.h>)
#include <omniscript/Statements/LiteralStatement.h>
#define OS_HAS_LITERAL_STATEMENTS 1
#elif __has_include(<omniscript/Statements/Literals.h>)
#include <omniscript/Statements/Literals.h>
#define OS_HAS_LITERAL_STATEMENTS 1
#endif

namespace Omniscript {

// Stage C2a/C2b (ParseObjects.cpp)
bool isInterfaceName(const std::string& n);
bool typePromisesInterface(const std::string& type, const std::string& iface);

std::string instanceAliasTarget(const std::string& name);
std::string canonicalTypeName(const std::string& name);
// ExpressionStatements.cpp: `can implicit as T` (a user struct/class VALUE converts to T where a T is expected).
bool hasImplicitConversion(SymbolTableType scope, const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to);
std::string castHookSuffix(const std::shared_ptr<Type>& target, bool implicitHook);
extern bool g_anyImplicitConversion;                 // ParseObjects.cpp: true once a `can implicit as T` was parsed
extern SymbolTableType g_coerceScope;                // scope of the call being resolved (read by coerceArgumentTypes)

namespace {
// Rewrites every identifier in a printed type ("* L.List_Json__JsonValue_ptr") to its canonical
// spelling: a generic-instance alias (L.List_X -> Iter.List_X) or an imported-type alias
// (Str.String -> String). Two spellings of one type then print identically.
std::string canonicalTypeSpelling(const std::string& s) {
    std::string out;
    size_t i = 0;
    auto isId = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '.'; };
    while (i < s.size()) {
        if (!isId(s[i])) { out += s[i++]; continue; }
        size_t j = i;
        while (j < s.size() && isId(s[j])) ++j;
        std::string tok = s.substr(i, j - i);
        std::string t = instanceAliasTarget(tok);
        if (!t.empty()) tok = t;
        tok = canonicalTypeName(tok);
        out += tok;
        i = j;
    }
    return out;
}

// True for `closure(...) => R` passed where `fn(...) => R` is required. Decided from the printed types too, so it holds
// even when the closure flag is not on the Type object the argument carries.
bool isClosureToPlainFn(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to) return false;
    auto ff = std::dynamic_pointer_cast<FunctionType>(from);
    auto tf = std::dynamic_pointer_cast<FunctionType>(to);
    if (ff && tf) return ff->isClosure && !tf->isClosure;
    const std::string fs = from->toString(), ts = to->toString();
    return fs.rfind("closure(", 0) == 0 && ts.rfind("fn(", 0) == 0;
}

// Derived* -> Base* (single inheritance: the base is embedded at element 0, so the address is unchanged).
bool isDerivedToBasePointer(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to || !from->isPointer() || !to->isPointer()) return false;
    auto fromClass = std::dynamic_pointer_cast<UserDefinedType>(from->getPointeeType());
    auto toClass = std::dynamic_pointer_cast<UserDefinedType>(to->getPointeeType());
    return fromClass && toClass && fromClass->name != toClass->name &&
           fromClass->derivesFrom(toClass->name);
}

// Same as isDerivedToBasePointer, but resolves the class chain through the scope. A type written in a signature
// (`p: B&`) is a placeholder UserDefinedType without baseTypes, so derivesFrom() alone cannot see the bases.
bool classDerivesFromInScope(const std::string& derived, const std::string& base, SymbolTableType scope, int depth = 0) {
    if (depth > 16 || derived.empty() || base.empty()) return false;
    if (derived == base) return true;
    // The registered type carries baseTypes; a name written in a signature is only a placeholder.
    auto cls = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(derived));
    if (!cls || cls->baseTypes.empty()) {
        auto expr = scope->get(derived);
        auto viaSym = expr ? std::dynamic_pointer_cast<UserDefinedType>(expr->getType()) : nullptr;
        if (viaSym && !viaSym->baseTypes.empty()) cls = viaSym;
    }
    if (!cls) return false;
    for (const auto& b : cls->baseTypes) {
        auto bu = std::dynamic_pointer_cast<UserDefinedType>(b);
        if (bu && classDerivesFromInScope(bu->name, base, scope, depth + 1)) return true;
    }
    return false;
}

// C2b: `T*` where `I*` is expected, T promising interface I (`T can I`): converted without `as`.
bool isInterfaceUpcastPointer(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    if (!from || !to || !from->isPointer() || !to->isPointer()) return false;
    auto fromClass = std::dynamic_pointer_cast<UserDefinedType>(from->getPointeeType());
    auto toClass = std::dynamic_pointer_cast<UserDefinedType>(to->getPointeeType());
    return fromClass && toClass && fromClass->name != toClass->name &&
           isInterfaceName(toClass->name) && !isInterfaceName(fromClass->name) &&
           typePromisesInterface(fromClass->name, toClass->name);
}

bool isDerivedToBasePointerInScope(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to, SymbolTableType scope) {
    if (!from || !to || !from->isPointer() || !to->isPointer()) return false;
    if (isInterfaceUpcastPointer(from, to)) return true;
    auto fromClass = std::dynamic_pointer_cast<UserDefinedType>(from->getPointeeType());
    auto toClass = std::dynamic_pointer_cast<UserDefinedType>(to->getPointeeType());
    return fromClass && toClass && fromClass->name != toClass->name &&
           classDerivesFromInScope(fromClass->name, toClass->name, scope);
}

// Type::isSameOrCastableTo, plus: two alias spellings of the same type are the same type.
bool isSameOrCastableToAliased(const std::shared_ptr<Type>& from, const std::shared_ptr<Type>& to) {
    // fn(T) => R converts to closure(T) => R; the reverse never does. Same-flavour pairs fall through.
    if (from && to) {
        auto ff = std::dynamic_pointer_cast<FunctionType>(from);
        auto tf = std::dynamic_pointer_cast<FunctionType>(to);
        if (ff && tf && ff->isClosure != tf->isClosure) {
            if (ff->isClosure) return false;
            return ff->isCompatibleWith(tf);
        }
    }
    // Belt and braces for the check above: a closure never converts to a plain fn, whatever Type subclass carries it.
    if (isClosureToPlainFn(from, to)) return false;
    if (Type::isSameOrCastableTo(from, to)) return true;
    if (!from || !to) return false;
    if (isDerivedToBasePointer(from, to)) return true;
    return canonicalTypeSpelling(from->toString()) == canonicalTypeSpelling(to->toString());
}
} // namespace

namespace {
// When two types print identically but are not compatible, the plain message is useless.
// Add kind / pointer-ness / pointee / object identity so the cause is visible.
std::string describeTypeForDiag(const std::shared_ptr<Type>& t) {
    if (!t) return "<null>";
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%p", static_cast<const void*>(t.get()));
    std::string out = t->toString() + " [kind=" + std::string(t->kindName()) +
                      ", pointer=" + (t->isPointer() ? "yes" : "no");
    if (auto pointee = t->getBasePointeeType()) {
        out += ", pointee=" + pointee->toString() + "/" + std::string(pointee->kindName());
    }
    out += ", id=" + std::string(buf) + "]";
    return out;
}

std::string bindMismatchMessage(const std::string& argTypeStr, const std::string& paramName,
                                const std::shared_ptr<Type>& got, const std::shared_ptr<Type>& want) {
    std::string msg = "Cannot bind argument of type '" + argTypeStr + "' to parameter '" + paramName +
                      "'; expected '" + (want ? want->toString() : std::string("<null>")) + "'";
    if (isClosureToPlainFn(got, want)) {
        msg += "\n  A closure cannot be passed where a plain fn is required (it carries captured variables a plain fn cannot hold)."
               "\n  Declare the parameter as 'closure(...) => ...', or pass a plain function.";
    }
    if (want && argTypeStr == want->toString()) {
        msg += "\n  Both types print identically but are not compatible:"
               "\n    argument:  " + describeTypeForDiag(got) +
               "\n    parameter: " + describeTypeForDiag(want);
    }
    return msg;
}
} // namespace

namespace {
// A `T&` parameter takes the argument's address implicitly: the caller writes `a * b` / `f(b)`, not `a * &b`.
// At IR level a reference parameter is a plain `ptr`, so an argument that evaluated to a T *value* must be turned
// into its address here. That is exactly what `&b` produces (a ReferenceTo), and the IR generator's
// ReferenceExpression handling already covers variables, fields, array elements and temporaries.
// Returns the address expression (typed T*), or nullptr when nothing needs wrapping: the parameter is not a
// reference, or the argument already is a pointer / reference (`f(&b)` keeps working unchanged).
// `arg` is the AST argument, `value` what it evaluated to.
// Does an argument of type `arg` bind to the `T&` parameter `param`? A plain T, a T& or a T* all do.
bool bindsToReferenceReferent(const std::shared_ptr<Type>& arg, const std::shared_ptr<Type>& param) {
    if (!arg || !param || !param->isReference()) return false;
    auto referent = param->getReferencedType();
    if (!referent) return false;
    std::shared_ptr<Type> a = arg;
    if (a->isReference()) a = a->getReferencedType();
    else if (a->isPointer()) a = a->getPointeeType();
    if (!a) return false;
    if (canonicalTypeSpelling(a->toString()) == canonicalTypeSpelling(referent->toString())) return true;
    // Derived -> Base& (base embedded at element 0: same address).
    auto aCls = std::dynamic_pointer_cast<UserDefinedType>(a);
    auto rCls = std::dynamic_pointer_cast<UserDefinedType>(referent);
    return aCls && rCls && aCls->name != rCls->name && aCls->derivesFrom(rCls->name);
}

// A receiver of type `T&` (or `D&`) passed as the implicit `this` (a Base*): a reference is an address at IR level.
bool referenceBindsToThisPointer(const std::shared_ptr<Type>& arg, const std::shared_ptr<Type>& param) {
    if (!arg || !param || !arg->isReference() || !param->isPointer()) return false;
    auto referent = arg->getReferencedType();
    auto pointee = param->getPointeeType();
    if (!referent || !pointee) return false;
    if (canonicalTypeSpelling(referent->toString()) == canonicalTypeSpelling(pointee->toString())) return true;
    auto rCls = std::dynamic_pointer_cast<UserDefinedType>(referent);
    auto pCls = std::dynamic_pointer_cast<UserDefinedType>(pointee);
    return rCls && pCls && rCls->name != pCls->name && rCls->derivesFrom(pCls->name);
}

std::shared_ptr<Expression> bindToReferenceParameter(
    const std::shared_ptr<Statement>& arg,
    const std::shared_ptr<Expression>& value,
    const std::shared_ptr<Type>& paramType,
    SymbolTableType scope,
    const auto& span) {
    if (!arg || !value || !paramType || !paramType->isReference()) return nullptr;
    auto valueType = value->getType();
    if (!valueType || valueType->isPointer() || valueType->isReference()) return nullptr;
    auto referent = paramType->getReferencedType();
    if (!referent) return nullptr;

    auto ptrType = Type::createPointerType(referent);
    auto ref = std::make_shared<ReferenceTo>(arg);
    ref->setType(ptrType);
    ref->setRootType(ptrType);
    ref->setSpan(span);
    return ref->express(scope);
}
} // namespace

namespace {
// Resolves the type of a variable holding a function pointer to its FunctionType.
// `type X = fn(...) => T;` registers "X" (pointer) and "*X" (the function type) in the scope;
// `let f: X;` leaves the variable typed as the user-defined name "X".
struct FnPtrInfo {
    std::shared_ptr<FunctionType> fn;
    std::string typeName; // alias name, empty if the variable is typed `fn(...)` directly
};

FnPtrInfo resolveFunctionPointerType(std::shared_ptr<Type> t, SymbolTableType scope) {
    FnPtrInfo info;
    for (int depth = 0; t && depth < 4; ++depth) {
        if (auto fn = std::dynamic_pointer_cast<FunctionType>(t)) {
            info.fn = fn;
            return info;
        }
        if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(t)) {
            if (auto target = scope->getType("*" + udt->name)) {
                if (auto fn = std::dynamic_pointer_cast<FunctionType>(target)) {
                    info.fn = fn;
                    info.typeName = udt->name;
                    return info;
                }
            }
            auto aliased = scope->getType(udt->name);
            if (!aliased || aliased == t) return info;
            t = aliased;
            continue;
        }
        if (t->isPointer()) {
            t = t->getPointeeType();
            continue;
        }
        break;
    }
    return info;
}
} // namespace

} // namespace Omniscript
