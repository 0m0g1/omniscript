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
static SymbolTableType g_coerceScope;                // scope of the call being resolved (read by coerceArgumentTypes)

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

std::shared_ptr<Expression> Call::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG();

    if (auto memberAccess = std::dynamic_pointer_cast<MemberAccess>(expr)) {
        return handleMemberAccessCall(memberAccess, scope);
    }

    // NEW: call through an expression that yields a function pointer.
    // Triggers for IndexAccess (arr[i](v)), ArrowAccess (p->fn(v)),
    // and Dereference ((*fp)(v)). MemberAccess is handled above; bare
    // GetVariable ("printf(...)", "f(...)") goes through the named-callee
    // path below, since a name might be a declared function (overloads
    // table, no value entry) OR a local fn-pointer variable.
    bool exprIsCallableAccess =
        std::dynamic_pointer_cast<IndexAccess>(expr) ||
        std::dynamic_pointer_cast<ArrowAccess>(expr) ||
        std::dynamic_pointer_cast<Dereference>(expr);

    if (exprIsCallableAccess) {
        auto calleeValue = expr->express(scope);
        if (!calleeValue || !calleeValue->getType()) {
            console.reportError(Console::RUNTIME_ERROR,
                "Failed to evaluate function-pointer callee",
                "To resolve this:\n1. Verify the callee expression is valid\n"
                "2. Check that its type resolves to a function pointer",
                this->getSpan());
            return nullptr;
        }
        std::shared_ptr<Type> fnType = calleeValue->getType();
        if (fnType->isPointer() && fnType->getPointeeType() &&
            fnType->getPointeeType()->isFunction()) {
            fnType = fnType->getPointeeType();
        }
        if (!fnType || !fnType->isFunction()) {
            console.reportError(Console::TYPE_ERROR,
                "Expression callee has type '" + fnType->toString() +
                "' which is not a function type",
                "To resolve this:\n1. Verify the callee returns a function pointer\n"
                "2. Check the element type of the array you're indexing",
                this->getSpan());
            return nullptr;
        }

        std::vector<std::shared_ptr<Expression>> argExprs;
        argExprs.reserve(args.size());
        for (auto& a : args) {
            auto e = a->express(scope);
            if (!e) return nullptr;
            argExprs.push_back(e);
        }

        auto callExpr = std::make_shared<CallExpression>(
            calleeValue, argExprs,
            std::dynamic_pointer_cast<FunctionType>(fnType));
        callExpr->setSpan(this->getSpan());
        return callExpr;
    }

    // NEW: call through a function-pointer expression, e.g. transforms[j](v),
    // obj->callback(x), or a local fn pointer. The callee is an arbitrary
    // expression whose type is FunctionType (or *FunctionType).
    if (expr && !std::dynamic_pointer_cast<NamedStatement>(expr)) {
        std::shared_ptr<Type> exprType;
        if (auto typed = std::dynamic_pointer_cast<TypedStatement>(expr)) {
            exprType = typed->getType();
        }
        if (exprType) {
            std::shared_ptr<Type> fnType = exprType;
            if (exprType->isPointer() && exprType->getPointeeType() &&
                exprType->getPointeeType()->isFunction()) {
                fnType = exprType->getPointeeType();
            }
            if (fnType && fnType->isFunction()) {
                auto calleeVal = expr->express(scope);
                if (!calleeVal) return nullptr;

                std::vector<std::shared_ptr<Expression>> argExprs;
                argExprs.reserve(args.size());
                for (auto& a : args) {
                    auto e = a->express(scope);
                    if (e) argExprs.push_back(e);
                }

                auto callExpr = std::make_shared<CallExpression>(
                    calleeVal, argExprs, std::dynamic_pointer_cast<FunctionType>(fnType));
                callExpr->setSpan(this->getSpan());
                return callExpr;
            }
        }
    }
    
    // Resolve target name and context
    auto named = std::dynamic_pointer_cast<NamedStatement>(expr);
    std::string targetName = named ? named->getName() : instanceName;

    // Step 8: `Box<int>()` arrives as a call of "Box_int". If that names an instance of a generic CLASS, create the
    // instance and call its constructor under the instance name.
    {
        std::string classInstance;
        if (!scope->get(callee) && scope->getOverloads(callee).empty() &&
            GenericInstantiator::ensureClassInstanceByCallee(callee, classInstance)) {
            if (targetName == callee) targetName = classInstance;
            callee = classInstance;
        }
    }

    // `Str.String{}` after `module Str = import "String.os"` of an already loaded module: the
    // struct is registered under its canonical name (`String`), not the alias-qualified one.
    {
        const std::string canon = canonicalTypeName(callee);
        if (canon != callee) {
            auto isTypeSymbol = [&](const std::string& n) {
                auto e = scope->get(n);
                return std::dynamic_pointer_cast<StructExpression>(e) || std::dynamic_pointer_cast<ClassExpression>(e);
            };
            DEBUG_LOG("[Call] Canonical callee '" + canon + "': struct/class symbol=" +
                      std::string(isTypeSymbol(canon) ? "yes" : "no"));
            if (!isTypeSymbol(callee) && isTypeSymbol(canon)) {
                DEBUG_LOG("[Call] Constructor '" + callee + "' resolved through its canonical name '" + canon + "'.");
                if (targetName == callee) targetName = canon;
                callee = canon;
            }
        }
    }
    std::string impliedTargetName = resolveImpliedTargetName(targetName);
    std::string contextualName = buildContextualName(targetName, impliedTargetName, scope);
    // A struct/class name used as a callee is a constructor call, so an inherited access
    // context must not turn its name into 'Context.Type'.
    auto plainCallee = scope->get(callee);
    const bool calleeIsType = plainCallee &&
        (std::dynamic_pointer_cast<StructExpression>(plainCallee) ||
         std::dynamic_pointer_cast<ClassExpression>(plainCallee));

    // A bare `method(...)` inside a class means `this.method(...)` (or `Owner.method(...)` for a static method).
    // Only when nothing else answers to the name, so free functions and local function values keep their meaning.
    // A statement call `m();` inherits the class name as its access context; a class name is not a receiver.
    const bool noReceiver = accessContext.empty() || (accessContext.size() == 1 &&
        std::dynamic_pointer_cast<ClassExpression>(scope->get(accessContext.front())));
    const bool bareCall = noReceiver &&
        (!expr || std::dynamic_pointer_cast<GetVariable>(expr)) &&
        (targetName.empty() || targetName == callee || (isFromAssignment && targetName == instanceName));
    if (bareCall && !plainCallee && scope->getOverloads(callee).empty()) {
        std::string findImplicitMethodOwner(SymbolTableType, const std::string&, bool&);
        bool isStaticMethod = false;
        const std::string owner = findImplicitMethodOwner(scope, callee, isStaticMethod);
        if (!owner.empty() && (isStaticMethod || scope->get("this"))) {
            // `let x = method(...)`: declare `x` from the call's value (same as the function-pointer path below).
            if (isFromAssignment && !instanceName.empty()) {
                auto valueCall = std::make_shared<Call>(*this);
                valueCall->isFromAssignment = false;
                valueCall->instanceName.clear();
                auto declaration = std::make_shared<AssignVariable>(instanceName, nullptr, valueCall);
                declaration->setSpan(this->getSpan());
                return declaration->express(scope);
            }
            if (isStaticMethod) {
                contextualName = owner + "." + callee;
            } else {
                auto self = std::make_shared<GetVariable>("this");
                self->setSpan(this->getSpan());
                // `b = method();` arrives with instanceName == "b" (the assignment target). The implicit receiver is
                // built from instanceName first (addThisArgument), so route through a copy that has none: the
                // receiver must be `this`, not the variable being assigned.
                auto receiverCall = std::make_shared<Call>(*this);
                receiverCall->instanceName.clear();
                receiverCall->isFromAssignment = false;
                return receiverCall->handleMemberAccessCall(self, scope);
            }
        }
    }
    
    DEBUG_LOG("The callee is '" + callee + "' target name is '" + targetName + "' and instance name is '" + instanceName + "'.");
    logArgumentDetails();
    
    // Lazy generic functions: `sort<i32>(...)` arrives as callee `sort_i32`. If nothing by that name
    // exists yet but it names an instance of a registered function template, create it now.
    if (!calleeIsType && GenericInstantiator::hasFunctionTemplates() &&
        scope->getOverloads(contextualName).empty() && scope->getOverloads(callee).empty()) {
        if (!GenericInstantiator::ensureFunctionInstanceByCallee(callee) &&
            (instanceName.empty() || isFromAssignment) &&
            !std::dynamic_pointer_cast<MemberAccess>(expr) && !args.empty()) {
            // Bare `f(x, y)`: infer the type arguments from the argument types (positional arguments only).
            // A bare integer literal is typed i8 by the front end. An i8-typed argument that is not a plain
            // name, member access or call is treated as a literal: it is flagged and defaults to `int`
            // (it never overrides a type another argument fixed).
            auto isNameOrCall = [](const std::shared_ptr<Statement>& a) {
                return std::dynamic_pointer_cast<NamedStatement>(a) ||
                       std::dynamic_pointer_cast<MemberAccess>(a) ||
                       std::dynamic_pointer_cast<Call>(a);
            };
            // "Soft" argument: a bare numeric literal (`5`, `2.0`, also `-5` or `1 + 2`, which are i8 too).
            // It defaults to int / double and never overrides a type another argument fixed.
            auto isSoftLiteral = [&](const std::shared_ptr<Statement>& a, const std::shared_ptr<Type>& t) {
#ifdef OS_HAS_LITERAL_STATEMENTS
                if (std::dynamic_pointer_cast<IntegerLiteral>(a) || std::dynamic_pointer_cast<FloatLiteral>(a)) return true;
#endif
                return mangleTypeName(t) == "i8" && !isNameOrCall(a);
            };
            std::vector<std::shared_ptr<Type>> argTypes;
            std::vector<bool> literalInts;
            auto evaluatedArgs = evaluateArguments(scope);
            bool inferable = evaluatedArgs.size() == args.size();
            for (size_t i = 0; inferable && i < evaluatedArgs.size(); ++i) {
                if (!evaluatedArgs[i] || !evaluatedArgs[i]->getType() || !evaluatedArgs[i]->name.empty()) {
                    inferable = false;
                    break;
                }
                // A string literal evaluates to the internal UTF-8 string type, but the statement itself is typed
                // `char*`. Infer from the statement type for non-name literals so `id("abc")` binds T = char*.
                auto inferType = evaluatedArgs[i]->getType();
                if (!isNameOrCall(args[i])) {
                    if (auto typedArg = std::dynamic_pointer_cast<TypedStatement>(args[i])) {
                        auto st = typedArg->getType();
                        if (st && !st->isInvalid() && std::dynamic_pointer_cast<PointerType>(st)) inferType = st;
                    }
                }
                argTypes.push_back(inferType);
                literalInts.push_back(isSoftLiteral(args[i], evaluatedArgs[i]->getType()));
            }
            std::string suffix, inferError;
            if (inferable && GenericInstantiator::inferFunctionTypeArgs(callee, argTypes, literalInts, suffix, inferError)) {
                const std::string inferred = "_" + suffix;
                if (GenericInstantiator::ensureFunctionInstanceByCallee(callee + inferred)) {
                    DEBUG_LOG("[Call] Inferred generic call '" + callee + "' -> '" + callee + inferred + "'.");
                    callee += inferred;
                    if (!targetName.empty()) targetName += inferred;
                    contextualName += inferred;
                }
            } else if (!inferError.empty()) {
                console.reportError(
                    Console::TYPE_ERROR,
                    inferError,
                    "Write the type arguments explicitly, e.g. " + callee + "<i32>(...).",
                    this->getSpan());
                return nullptr;
            }
        }
    }

    // Constrained generics (`function add<T extends ...>`) are declared as one specialization per allowed type
    // (`add_int`, `add_i64`, ...), so a bare `add(a, b)` finds nothing by its plain name. Infer the specialization
    // from the argument types: try every spelling of each argument's type, as one piece per distinct type and as
    // one piece per argument, and take the first `<callee>_<pieces>` that exists (C08, G02, G04, G05).
    if (!calleeIsType && !args.empty() && (instanceName.empty() || isFromAssignment) &&
        !std::dynamic_pointer_cast<MemberAccess>(expr) &&
        scope->getOverloads(contextualName).empty() && scope->getOverloads(callee).empty()) {
        auto isNameOrCallArg = [](const std::shared_ptr<Statement>& a) {
            return std::dynamic_pointer_cast<NamedStatement>(a) ||
                   std::dynamic_pointer_cast<MemberAccess>(a) ||
                   std::dynamic_pointer_cast<Call>(a);
        };
        auto spellings = [](const std::string& canon) {
            static const std::vector<std::vector<std::string>> groups = {
                {"i8", "int8"}, {"i16", "int16", "short"}, {"i32", "int", "int32"}, {"i64", "int64", "long"},
                {"u8", "uint8"}, {"u16", "uint16"}, {"u32", "uint32", "uint"}, {"u64", "uint64"},
                {"f32", "float", "float32"}, {"f64", "double", "float64"}};
            for (const auto& g : groups) {
                for (const auto& n : g) if (n == canon) return g;
            }
            return std::vector<std::string>{canon};
        };
        auto evaluated = evaluateArguments(scope);
        bool usable = evaluated.size() == args.size();
        std::vector<std::string> canonPerArg;
        for (size_t i = 0; usable && i < evaluated.size(); ++i) {
            if (!evaluated[i] || !evaluated[i]->getType() || !evaluated[i]->name.empty()) { usable = false; break; }
            std::string canon = mangleTypeName(evaluated[i]->getType());
            if (canon == "i8" && !isNameOrCallArg(args[i])) canon = "i32";   // bare integer literal defaults to int
            canonPerArg.push_back(canon);
        }
        if (usable) {
            std::vector<std::string> distinct;
            for (const auto& c : canonPerArg) {
                if (std::find(distinct.begin(), distinct.end(), c) == distinct.end()) distinct.push_back(c);
            }
            std::string found;
            for (const auto* pieces : { &distinct, &canonPerArg }) {
                if (!found.empty()) break;
                // cartesian product of the spellings, capped
                std::vector<std::string> names{""};
                for (size_t k = 0; k < pieces->size(); ++k) {
                    std::vector<std::string> next;
                    for (const auto& prefix : names) {
                        for (const auto& sp : spellings((*pieces)[k])) {
                            next.push_back(k ? prefix + "__" + sp : sp);
                            if (next.size() >= 256) break;
                        }
                        if (next.size() >= 256) break;
                    }
                    names.swap(next);
                }
                for (const auto& n : names) {
                    if (!scope->getOverloads(callee + "_" + n).empty()) { found = "_" + n; break; }
                }
            }
            if (!found.empty()) {
                DEBUG_LOG("[Call] Constrained generic call '" + callee + "' -> '" + callee + found + "'.");
                callee += found;
                if (!targetName.empty()) targetName += found;
                contextualName += found;
            }
        }
    }

    // Find the callable
    // Bare `f(...)` with a stale/irrelevant inherited access context (e.g. `g = f(...)`):
    // if nothing matches the contextual name but a plain `f` exists, use `f` directly.
    // Probed silently because findCallable() reports an error on failure.
    if (contextualName != callee && instanceName.empty() &&
        !std::dynamic_pointer_cast<MemberAccess>(expr) &&
        scope->getOverloads(contextualName).empty() &&
        findOverloadsInContext(scope).empty() &&
        (!scope->getOverloads(callee).empty() || calleeIsType)) {
        DEBUG_LOG("[Call] Ignoring inherited access context for bare call to '" + callee + "'.");
        contextualName = callee;
    }
    std::shared_ptr<Expression> called = findCallable(contextualName, scope);
    if (!called && contextualName != callee && instanceName.empty() &&
        !std::dynamic_pointer_cast<MemberAccess>(expr)) {
        // Bare `f(...)` call carrying an inherited access context: try plain `f`.
        called = findCallable(callee, scope);
    }
    if (!called) {
        return nullptr;
    }

    // Step 5: access control. A class used as a callee is a constructor call; a method resolved through its
    // contextual name 'Owner.method' is checked against Owner. Names that are not registered classes are allowed.
    if (std::dynamic_pointer_cast<ClassExpression>(called)) {
        if (!checkClassMemberAccess(scope, callee, "constructor", this->getSpan())) return nullptr;
        if (!checkClassInstantiable(callee, this->getSpan())) return nullptr;   // step 6d: `S()` / `let x = S()` on an abstract class
    } else if (!calleeIsType && (scope->get(contextualName) || !scope->getOverloads(contextualName).empty())) {
        const size_t dot = contextualName.rfind('.');
        if (dot != std::string::npos &&
            !checkClassMemberAccess(scope, contextualName.substr(0, dot), callee, this->getSpan())) {
            return nullptr;
        }
    }
    
    std::string evaluatedCallee = getEvaluatedCalleeName(called, contextualName);
    DEBUG_LOG("[Call] Found callee '" + evaluatedCallee + "' of type '" + 
              (called->getType() ? called->getType()->toString() : "null") + "'");
    
    // Verify callable and extract parameters
    auto callable = std::dynamic_pointer_cast<Callable>(called);
    if (!callable) {
        // Indirect call through a variable holding a function pointer, e.g. `glClear(mask)`
        // where `let glClear: GLCLEAR;`.
        auto fp = resolveFunctionPointerType(called->getType(), scope);
        if (fp.fn) {
            // `let x = fp(...)`: declare `x` from the call's value (same as ordinary functions).
            if (isFromAssignment && !instanceName.empty()) {
                auto valueCall = std::make_shared<Call>(*this);
                valueCall->isFromAssignment = false;
                valueCall->instanceName.clear();

                auto declaration = std::make_shared<AssignVariable>(instanceName, nullptr, valueCall);
                declaration->setSpan(this->getSpan());
                return declaration->express(scope);
            }

            std::vector<std::shared_ptr<Expression>> argExprs;
            argExprs.reserve(args.size());
            for (const auto& arg : args) {
                auto argExpr = arg ? arg->express(scope) : nullptr;
                if (!argExpr) {
                    return nullptr; // the argument already reported its own error
                }
                argExprs.push_back(argExpr);
            }

            const size_t arity = fp.fn->getArity();
            if (argExprs.size() < arity || (!fp.fn->isVarArg && argExprs.size() != arity)) {
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Function pointer '%s' expects %zu argument(s) but %zu were provided",
                        callee.c_str(), arity, argExprs.size()),
                    "Check the argument list against the function pointer's type",
                    this->getSpan()
                );
                return nullptr;
            }

            type = fp.fn->getReturnType();
            const std::string calleeVariable = scope->resolveName(callee);
            auto callExpr = std::make_shared<CallExpression>(calleeVariable, argExprs, type);
            // Non-empty functionTypeName marks this as an indirect call in the IR generator.
            callExpr->functionTypeName = fp.typeName.empty() ? calleeVariable : fp.typeName;
            callExpr->setSpan(this->getSpan());
            return callExpr;
        }

        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure '%s' is a function or callable object\n"
            "2. Check for naming conflicts\n"
            "3. Verify type definitions",
            evaluatedCallee.c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("'%s' is not callable; it is of kind '%s'", 
                evaluatedCallee.c_str(),
                (called->getType() ? called->getType()->toString().c_str() : "null")),
            suggestion,
            this->getSpan()
        );
        return nullptr;
    }

    // `let x = f(...)` where f is an ordinary function (not a constructor):
    // the call only produces a value, so declare `x` in the current scope and
    // bind the call's result to it. Constructors keep the instance-name path below.
    if (isFromAssignment && !instanceName.empty() &&
        std::dynamic_pointer_cast<FunctionExpression>(called)) {
        auto valueCall = std::make_shared<Call>(*this);
        valueCall->isFromAssignment = false;
        valueCall->instanceName.clear();

        auto declaration = std::make_shared<AssignVariable>(instanceName, nullptr, valueCall);
        declaration->setSpan(this->getSpan());
        return declaration->express(scope);
    }
    
    auto parameters = callable->cloneParameters();

    // `let a = T(args)` on a struct that declares constructors: bind the arguments to the matching
    // constructor's parameters. Binding them to the struct's FIELDS only works when a constructor
    // happens to take the same types as the fields (`Res(n: char*)` over `name: char*`), and fails for
    // `Buf(n: int)` over `data: u8*`. With no matching constructor the field binding below still applies.
    std::string boundCtorName;   // mangled name of the constructor the arguments were bound to (see CallExpression)
    if ((std::dynamic_pointer_cast<StructExpression>(called) || std::dynamic_pointer_cast<ClassExpression>(called)) && !args.empty()) {
        std::vector<std::shared_ptr<Expression>> ctorOverloads = scope->getOverloads(evaluatedCallee + ".constructor");
        if (ctorOverloads.empty() && callee != evaluatedCallee) ctorOverloads = scope->getOverloads(callee + ".constructor");
        if (!ctorOverloads.empty()) {
            auto evaluatedArgs = evaluateArguments(scope);
            if (evaluatedArgs.size() == args.size()) {
                // Rank every candidate instead of taking the first one the arguments can be cast to. Per parameter:
                // 0 = same type, 1 = both are char-like pointers (a string literal to `char*`), 2 = any other
                // castable pair. `String(src: char*)` must beat `String(a: Arena*)` for `String("text")`; before,
                // only a textually identical type counted as exact, so the first declared overload (Arena*) won.
                std::shared_ptr<FunctionExpression> best;
                int bestScore = -1;
                auto isCharPtr = [](const std::shared_ptr<Type>& t) {
                    auto pointee = (t && t->isPointer()) ? t->getPointeeType() : nullptr;
                    return pointee && (pointee->isChar(8) || pointee->isString(8) ||
                                       pointee->getKind() == Kind::UInt8 || pointee->getKind() == Kind::Int8);
                };
                for (const auto& o : ctorOverloads) {
                    auto fe = std::dynamic_pointer_cast<FunctionExpression>(o);
                    if (!fe) continue;
                    auto ps = fe->cloneParameters();
                    if (!ps.empty() && ps.front() && ps.front()->getName() == "this") ps.erase(ps.begin());
                    if (ps.size() != evaluatedArgs.size()) continue;
                    bool ok = true;
                    int score = 0;
                    for (size_t i = 0; i < ps.size(); ++i) {
                        auto at = evaluatedArgs[i] ? evaluatedArgs[i]->getType() : nullptr;
                        auto pt = ps[i] ? ps[i]->getType() : nullptr;
                        if (!at || !pt) { ok = false; break; }
                        if (at->toString() == pt->toString() ||
                            canonicalTypeSpelling(at->toString()) == canonicalTypeSpelling(pt->toString())) {
                            continue;                                    // exact: adds 0
                        }
                        if (!Type::isSameOrCastableTo(at, pt)) { ok = false; break; }
                        score += (isCharPtr(at) && isCharPtr(pt)) ? 1 : 2;
                    }
                    if (!ok) continue;
                    if (!best || score < bestScore) { best = fe; bestScore = score; }
                    if (score == 0) break;
                }
                if (best) {
                    DEBUG_LOG("[Call] Binding the arguments of '" + callee + "' to its constructor parameters.");
                    parameters = best->cloneParameters();
                    if (!parameters.empty() && parameters.front() && parameters.front()->getName() == "this")
                        parameters.erase(parameters.begin());
                    boundCtorName = best->mangledName;
                }
            }
        }
    }

    type = callable->getType();
    if (type->isFunction()) {
        DEBUG_LOG("The function's return type is '" + type->getReturnType()->toString() + "'.");
        type = type->getReturnType();
    }
    
    // Process arguments and create call
    auto localScope = scope->createChildScope("call_" + evaluatedCallee);
    std::vector<std::shared_ptr<Expression>> collectedArgs;
    
    if (!processArguments(parameters, localScope, scope, collectedArgs)) {
        return nullptr;
    }

    // --safety-check: remember what each argument can be, so a parameter's bounds are settled at its callers.
    if (SafeRegions::checkEverything()) {
        bool positional = true;
        for (const auto& a : args) if (std::dynamic_pointer_cast<ArgumentStatement>(a)) positional = false;
        if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(called))
            SafeRanges::noteCall(fe->mangledName, args, positional, this->getSpan());
    }
    
    auto created = createCallExpression(evaluatedCallee, parameters, localScope, called, collectedArgs);
    if (!boundCtorName.empty()) {
        if (auto ce = std::dynamic_pointer_cast<CallExpression>(created)) ce->ctorMangledName = boundCtorName;
    }
    return created;
}

std::shared_ptr<Expression> Call::handleMemberAccessCall(
    std::shared_ptr<Statement> memberAccess, SymbolTableType scope) {
    
    DEBUG_LOG("[Call] Handling member access call");
    
    // First, evaluate the member access to get its expression and type
    auto memberExpr = memberAccess->express(scope);
    if (!memberExpr) {
        std::string suggestion = "To resolve this:\n"
                               "1. Verify the base object exists\n"
                               "2. Check member accessibility\n"
                               "3. Ensure proper initialization";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate member access expression",
            suggestion,
            memberAccess->getSpan()
        );
        return nullptr;
    }
    
    // Extract the type name from the member access type
    auto memberType = memberExpr->getType();
    std::string baseTypeName;
    
    if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(memberType)) {
        baseTypeName = udt->name;
    } else if (auto pointeeType = memberType->getBasePointeeType()) {
        if (auto pointeeUdt = std::dynamic_pointer_cast<UserDefinedType>(pointeeType)) {
            baseTypeName = pointeeUdt->name;
        }
    }
    
    if (baseTypeName.empty()) {
        std::string suggestion = "To resolve this:\n"
                               "1. Check type definition is complete\n"
                               "2. Verify proper type imports\n"
                               "3. Ensure correct type hierarchy";
        console.reportError(
            Console::TYPE_ERROR,
            "Could not determine base type for member access",
            suggestion,
            memberAccess->getSpan()
        );
        return nullptr;
    }
    
    // Build method name: TypeName.methodName
    std::string methodName = baseTypeName + "." + callee;
    DEBUG_LOG("[Call] Looking for method: " + methodName);
    
    // Find the method
    std::shared_ptr<Expression> method = scope->get(methodName);
    if (!method) {
        // Try overload resolution
        auto overloads = scope->getOverloads(methodName);
        if (!overloads.empty()) {
            method = resolveMethodOverload(overloads, memberExpr, scope);
        }
    }

    // Step 2: inherited method. The nearest base that declares it wins; its `this` parameter is a Base*,
    // and the derived address is the same (base embedded at element 0).
    std::string methodOwnerName = baseTypeName;   // step 5: the class that declares the method
    if (!method) {
        const std::string owner = findMethodOwnerInBases(scope, baseTypeName, callee);
        if (!owner.empty()) {
            const std::string inheritedName = owner + "." + callee;
            method = scope->get(inheritedName);
            if (!method) {
                auto inheritedOverloads = scope->getOverloads(inheritedName);
                if (!inheritedOverloads.empty()) method = resolveMethodOverload(inheritedOverloads, memberExpr, scope);
            }
            if (method) { methodName = inheritedName; methodOwnerName = owner; }
        }
    }

    // Step 5: access check against the declaring class (`this.__base.constructor(x)` is a public ctor: allowed).
    if (method && !checkClassMemberAccess(scope, methodOwnerName, callee, memberAccess->getSpan())) {
        return nullptr;
    }

        if (!method) {
        auto userType = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(baseTypeName));
        if (userType) {
            for (int i = 0; i < (int)userType->paramTypes.size(); ++i) {
                if (userType->paramTypes[i]->getParameterName() != callee) continue;

                auto fieldType = userType->paramTypes[i];
                std::shared_ptr<Type> fnType = fieldType;
                if (fieldType->isPointer() && fieldType->getPointeeType() &&
                    fieldType->getPointeeType()->isFunction()) {
                    fnType = fieldType->getPointeeType();
                }
                if (!fnType || !fnType->isFunction()) continue;

                auto fieldAccess = std::make_shared<MemberAccessExpression>(
                    memberExpr, baseTypeName, "", callee,
                    i, fieldType, nullptr);
                fieldAccess->type = fieldType;
                fieldAccess->setSpan(this->getSpan());

                std::vector<std::shared_ptr<Expression>> argExprs;
                argExprs.reserve(args.size());
                for (auto& a : args) {
                    auto e = a->express(scope);
                    if (!e) return nullptr;
                    argExprs.push_back(e);
                }

                auto callExpr = std::make_shared<CallExpression>(
                    fieldAccess, argExprs,
                    std::dynamic_pointer_cast<FunctionType>(fnType));
                callExpr->setSpan(this->getSpan());
                return callExpr;
            }
        }
    }
    
    if (!method) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check method '%s' exists in type '%s'\n"
            "2. Verify method visibility\n"
            "3. Check for correct namespace or imports",
            callee.c_str(), baseTypeName.c_str()
        );
        console.reportError(
            Console::SEMANTIC_ERROR,
            Console::formatString("Method '%s' not found", methodName.c_str()),
            suggestion,
            this->getSpan()
        );
        return nullptr;
    }
    
    // Verify it's callable
    auto callable = std::dynamic_pointer_cast<Callable>(method);
    if (!callable) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure '%s' is a method or callable\n"
            "2. Check for naming conflicts\n"
            "3. Verify type definitions",
            methodName.c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("'%s' is not callable", methodName.c_str()),
            suggestion,
            this->getSpan()
        );
        return nullptr;
    }
    
    // Get parameters first: the method signature owns the canonical 'this' pointer type
    auto parameters = callable->cloneParameters();
    type = callable->getType();
    if (type->isFunction()) {
        type = type->getReturnType();
    }

    // Prepare arguments with 'this' as first argument (same scheme as MemberAccess::express)
    std::shared_ptr<Type> thisPtrType;
    if (!parameters.empty() && parameters[0]->getType() && parameters[0]->getType()->isPointer()) {
        thisPtrType = parameters[0]->getType();
    } else if (memberType->isPointer()) {
        thisPtrType = memberType;
    } else {
        thisPtrType = Type::createPointerType(memberType);
    }

    std::shared_ptr<Statement> thisArg;
    if (memberType->isPointer() || memberType->isReference()) {
        // Already an address (a reference is a plain ptr at IR level): pass the member access itself
        thisArg = memberAccess;
    } else {
        // Reference the member access *statement* (not its debug string, which is not a scope key)
        auto ref = std::make_shared<ReferenceTo>(std::static_pointer_cast<Statement>(memberAccess));
        ref->setType(thisPtrType);
        ref->setRootType(thisPtrType);
        ref->setSpan(this->getSpan());
        thisArg = ref;
    }

    std::vector<std::shared_ptr<Statement>> methodArgs;
    methodArgs.push_back(thisArg);
    
    // Add the original arguments
    methodArgs.insert(methodArgs.end(), args.begin(), args.end());
    
    // Replace args with method args for processing (restored afterwards)
    auto originalArgs = std::move(args);
    args = std::move(methodArgs);
    
    auto localScope = scope->createChildScope("call_" + methodName);
    std::vector<std::shared_ptr<Expression>> collectedArgs;
    
    if (!processArguments(parameters, localScope, scope, collectedArgs)) {
        args = std::move(originalArgs);
        return nullptr;
    }
    
    // --safety-check: remember what each argument can be, so a parameter's bounds are settled at its callers.
    if (SafeRegions::checkEverything()) {
        bool positional = true;
        for (const auto& a : args) if (std::dynamic_pointer_cast<ArgumentStatement>(a)) positional = false;
        if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(method))
            SafeRanges::noteCall(fe->mangledName, args, positional, this->getSpan());
    }

    // Step 4: constructors are registered under their mangled name (`A.constructor_i32`...), so the explicit
    // parent call `this.__base.constructor(x)` must call the resolved overload, not the bare `A.constructor`.
    std::string emittedName = methodName;
    // A bare method call (receiver `this`, not a member access): codegen needs the mangled name, as `this.m()` uses.
    if (!std::dynamic_pointer_cast<MemberAccess>(memberAccess)) {
        const std::string mangled = getEvaluatedCalleeName(method, methodName);
        if (!mangled.empty()) emittedName = mangled;
    }
    if (callee == "constructor") {
        if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(method)) {
            if (!fe->mangledName.empty()) emittedName = fe->mangledName;
        }
    }
    auto callResult = createCallExpression(emittedName, parameters, localScope, method, collectedArgs);
    // (Virtual dispatch is decided in codegen from the mangled callee, see IRGeneratorCodegen.cpp.)
    args = std::move(originalArgs);
    return callResult;
}

std::shared_ptr<Expression> Call::resolveMethodOverload(
    const std::vector<std::shared_ptr<Expression>>& overloads,
    std::shared_ptr<Expression> baseExpr,
    SymbolTableType scope) {
    
    DEBUG_LOG("[Call] Resolving method overload from " + std::to_string(overloads.size()) + " candidates");
    
    // The receiver of `this.__base.constructor(x)` (step 4) is a struct VALUE, while the method's `this` parameter
    // is a pointer: compare the address of the receiver too. Two passes: first an overload whose parameter count
    // fits the call (`this` + the written arguments), then any whose `this` fits (the previous behaviour).
    const auto receiverType = baseExpr->getType();
    const bool receiverIsValue = receiverType && !receiverType->isPointer() && !receiverType->isReference();
    const std::shared_ptr<Type> receiverAddrType = receiverIsValue ? Type::createPointerType(receiverType) : nullptr;

    for (int pass = 0; pass < 2; ++pass) {
        for (auto& overload : overloads) {
            auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(overload);
            if (!funcExpr) continue;

            auto paramList = funcExpr->getParameters();
            if (paramList.empty()) continue;

            // Check if first parameter matches the base expression type (for 'this')
            auto firstParam = std::dynamic_pointer_cast<FunctionInputExpression>(paramList[0]);
            if (!firstParam) continue;

            if (pass == 0) {
                bool variadic = false;
                for (const auto& pe : paramList) {
                    auto in = std::dynamic_pointer_cast<FunctionInputExpression>(pe);
                    if (in && in->isVariadic) variadic = true;
                }
                if (variadic || paramList.size() != args.size() + 1) continue;
            }

            if (isSameOrCastableToAliased(receiverType, firstParam->getType()) ||
                (receiverAddrType && isSameOrCastableToAliased(receiverAddrType, firstParam->getType()))) {
                // This overload is compatible with the base type
                DEBUG_LOG("[Call] Found compatible method overload: " + funcExpr->mangledName);
                return funcExpr;
            }
        }
    }
    
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Check method signature compatibility\n"
        "2. Verify base type '%s' has the method\n"
        "3. Ensure correct parameter types",
        baseExpr->getType()->toString().c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("No compatible method overload found for base type '%s'", 
            baseExpr->getType()->toString().c_str()),
        suggestion,
        this->getSpan()
    );
    return nullptr;
}

std::string Call::resolveImpliedTargetName(const std::string& targetName) {
    if (targetName == "this" && instanceName.empty()) {
        if (!accessContext.empty()) {
            return accessContext.back();
        } else {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure 'this' is used within a valid class/struct context\n"
                                   "2. Check for proper instance scope\n"
                                   "3. Verify method is called within a member function";
            console.reportError(
                Console::SEMANTIC_ERROR,
                "Accessing 'this' outside of any valid context",
                suggestion,
                this->getSpan()
            );
            return "";
        }
    }
    return "";
}

std::string Call::buildContextualName(const std::string& targetName, const std::string& impliedTargetName, SymbolTableType scope) {
    std::string contextualName;
    std::string actualTargetName = impliedTargetName.empty() ? targetName : impliedTargetName;
    
    // Handle member access expressions (like this.position.log)
    if (auto memberAccess = std::dynamic_pointer_cast<MemberAccess>(expr)) {
        // Get the type of the member access expression
        auto memberExpr = memberAccess->express(scope);
        if (memberExpr && memberExpr->getType()) {
            auto memberType = memberExpr->getType();
            std::string typeName;
            
            // Extract the type name from the member's type
            if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(memberType)) {
                typeName = udt->name;
            } else if (auto pointeeType = memberType->getBasePointeeType()) {
                if (auto pointeeUdt = std::dynamic_pointer_cast<UserDefinedType>(pointeeType)) {
                    typeName = pointeeUdt->name;
                }
            }
            
            if (!typeName.empty()) {
                contextualName = typeName + "." + callee;
                DEBUG_LOG("[Call] Built contextual name from member access type: " + contextualName);
                
                // Add 'this' argument for the member access target
                auto thisArg = std::make_shared<ReferenceTo>(memberAccess->toString());
                thisArg->setType(memberType);
                thisArg->setRootType(memberType);
                args.insert(args.begin(), thisArg);
                DEBUG_LOG("Added 'this' arg for member access: " + memberAccess->toString() + 
                          " of type: " + memberType->toString());
                
                return contextualName;
            }
        }
    }
    
    // Original logic for regular access contexts
    for (size_t i = 0; i < accessContext.size(); ++i) {
        if (!contextualName.empty()) contextualName += ".";
        
        if (i == 0 && !targetName.empty()) {
            auto obj = scope->get(actualTargetName);
            if (obj) {
                // A struct/class name is a type, not a receiver: a bare constructor call such as
                // `PerformanceConfig(120, 60)` must not get an implicit 'this' argument.
                const bool isTypeName = std::dynamic_pointer_cast<StructExpression>(obj) != nullptr ||
                                        std::dynamic_pointer_cast<ClassExpression>(obj) != nullptr;
                if (isTypeName) {
                    contextualName += accessContext[i];
                } else if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(obj->getType())) {
                    contextualName += udt->name;
                    addThisArgument(actualTargetName, udt);
                } else {
                    contextualName += accessContext[i];
                }
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify object '%s' is defined\n"
                    "2. Check scope accessibility\n"
                    "3. Ensure proper initialization",
                    actualTargetName.c_str()
                );
                // Not an object: the inherited access context may simply be stale
                // (e.g. `g = f(...)`). Don't report here; Call::express falls back
                // to a plain lookup and reports "Callable not found" if that fails too.
                (void)suggestion;
                DEBUG_LOG("[Call] '" + actualTargetName + "' is not an object in scope; "
                          "will fall back to a plain lookup if the contextual name fails.");
                contextualName += accessContext[i];
            }
        } else {
            contextualName += accessContext[i];
        }
        
        DEBUG_LOG("[MemberAccess] Trying contextual name: " + contextualName + "." + callee);
    }
    
    if (accessContext.empty()) {
        contextualName = callee;
    } else {
        contextualName += "." + callee;
    }
    
    return contextualName;
}

void Call::addThisArgument(const std::string& targetName, std::shared_ptr<UserDefinedType> udt) {
    auto thisArg = std::make_shared<ReferenceTo>(instanceName.empty() ? targetName : instanceName);
    thisArg->setType(Type::createPointerType(udt));
    thisArg->setRootType(thisArg->getType());
    thisArg->setSpan(this->getSpan());
    args.insert(args.begin(), thisArg);
    DEBUG_LOG("The 'this' arg is of instance '" + (instanceName.empty() ? targetName : instanceName) + 
              "' and of type '" + thisArg->getType()->toString() + "'.");
}

void Call::logArgumentDetails() {
    DEBUG_LOG("The args are ");
    DEBUG_LOG("===============");
    for (const auto& arg : args) {
        DEBUG_LOG("Arg: " + arg->toString());
        if (auto typed = std::dynamic_pointer_cast<TypedStatement>(arg)) {
            auto rootType = typed->getRootType();
            auto fallbackType = typed->getType();
            if (rootType) {
                DEBUG_LOG("Type: " + rootType->toString());
            } else if (fallbackType) {
                DEBUG_LOG("Type: " + fallbackType->toString());
            } else {
                DEBUG_LOG("Type: undefined");
            }
        } else {
            DEBUG_LOG("Not a TypedStatement");
        }
    }
    DEBUG_LOG("===============");
}

std::shared_ptr<Expression> Call::findCallable(const std::string& contextualName, SymbolTableType scope) {
    DEBUG_LOG("[Call] Evaluating call to '" + contextualName + "'");
    
    // Try overload resolution first
    auto overloads = scope->getOverloads(contextualName);
    if (overloads.empty()) {
        overloads = findOverloadsInContext(scope);
    }
    // TEMP diagnostics: which scope answers a bare-name call, and which candidates it holds.
    if (contextualName.find('.') == std::string::npos) {
        DEBUG_LOG("[CallScope] '" + contextualName + "' evaluated in scope '" + scope->getName() +
                  "' with " + std::to_string(overloads.size()) + " candidate(s); accessContext size " +
                  std::to_string(accessContext.size()));
        for (const auto& o : overloads) {
            if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(o)) {
                DEBUG_LOG("[CallScope]   candidate '" + fe->name + "' mangled '" + fe->mangledName + "' returns '" +
                          (fe->getType() ? fe->getType()->toString() : std::string("<none>")) + "'");
            }
        }
    }
    
    if (!overloads.empty()) {
        return resolveOverload(overloads, scope);
    }
    
    // Fall back to direct lookup
    auto result = scope->get(callee);
    if (result) {
        DEBUG_LOG("[Call] Direct lookup of '" + callee + "' gave '" + result->toString() + "' of type '" +
                  (result->getType() ? result->getType()->toString() : std::string("null")) + "'");
    }
    if (!result || !std::dynamic_pointer_cast<Callable>(result)) {
        // `Str.String{}` after `module Str = import "String.os"` of an already loaded module: the
        // constructor is registered under the type's own name (`String`), and the alias-qualified
        // name either does not exist or resolves to something that is not callable.
        std::vector<std::string> candidates;
        // The struct expression is stored under the exact name its type was created with
        // (ConstructStructPrototype: createUserDefinedType(name) + scope->set(name, structExpr)),
        // and `Str.String` is a type alias of that same type object. Ask the type for the key.
        if (auto aliasedType = scope->getType(callee)) {
            if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(aliasedType)) {
                if (udt->name != callee) candidates.push_back(udt->name);
            }
        }
        const std::string canon = canonicalTypeName(callee);
        if (canon != callee) candidates.push_back(canon);
        const size_t dot = callee.rfind('.');
        if (dot != std::string::npos) candidates.push_back(callee.substr(dot + 1));
        // The name itself: a same-named module alias (`module Thread = import "Thread.os"`) shadows the struct
        // `Thread`, which CreateModule keeps under "__struct__Thread"; the loop below looks there.
        candidates.push_back(callee);
        {
            auto t = scope->getType(callee);
            DEBUG_LOG("[Call] Constructor fallback for '" + callee + "': getType=" +
                      (t ? t->toString() + " (kind " + std::string(t->kindName()) + ")" : std::string("none")) +
                      ", " + std::to_string(candidates.size()) + " candidate(s)");
        }
        for (const auto& cand : candidates) {
            auto alt = scope->get(cand);
            if (!std::dynamic_pointer_cast<Callable>(alt)) {
                // A same-named module replaced the struct under this key; CreateModule kept it here.
                if (auto kept = scope->get("__struct__" + cand)) alt = kept;
            }
            DEBUG_LOG("[Call]   candidate '" + cand + "': " + (alt ? alt->toString().substr(0, 60) : std::string("not in scope")));
            const bool isCtor = alt && (std::dynamic_pointer_cast<StructExpression>(alt) ||
                                        std::dynamic_pointer_cast<ClassExpression>(alt));
            if (isCtor || (alt && std::dynamic_pointer_cast<Callable>(alt))) {
                DEBUG_LOG("[Call] '" + callee + "' resolved through '" + cand + "'.");
                callee = cand;
                result = alt;
                break;
            }
        }
    }
    if (!result) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify function '%s' is defined\n"
            "2. Check for correct scope or namespace\n"
            "3. Ensure proper import or module inclusion",
            callee.c_str()
        );
        console.reportError(
            Console::SEMANTIC_ERROR,
            Console::formatString("Callable '%s' not found", callee.c_str()),
            suggestion,
            this->getSpan()
        );
    }
    return result;
}

std::vector<std::shared_ptr<Expression>> Call::findOverloadsInContext(SymbolTableType scope) {
    auto& contextList = getAccessContext();
    std::string qualifiedName;
    
    for (size_t i = 0; i < contextList.size(); ++i) {
        if (!qualifiedName.empty()) {
            qualifiedName += ".";
        }
        qualifiedName += contextList[i];
        
        auto fullCalleeName = qualifiedName + "." + callee;
        auto overloads = scope->getOverloads(fullCalleeName);
        DEBUG_LOG("[Call] Attempting overload resolution for '" + fullCalleeName + "'");
        if (!overloads.empty()) {
            DEBUG_LOG("Found overloads for: " + fullCalleeName + "\n");
            return overloads;
        }
    }
    
    return {};
}

std::shared_ptr<Expression> Call::resolveOverload(
    const std::vector<std::shared_ptr<Expression>>& overloads, 
    SymbolTableType scope) {
    
    DEBUG_LOG("[Call] Found " + std::to_string(overloads.size()) + " overload candidates");

    // Prefer an overload whose parameter types equal the argument types exactly. Without this the
    // first candidate that can match through coercion wins: a bare `alloc(J_STR)` (int argument)
    // picked `Mem.alloc(UInt64)` ahead of the module's own `alloc(int)` just because it was
    // registered first and int coerces to u64. Order is otherwise unchanged (stable partition).
    std::vector<std::shared_ptr<Expression>> ordered = overloads;
    if (overloads.size() > 1) {
        bool anyNamed = false;
        for (const auto& a : args) {
            if (std::dynamic_pointer_cast<ArgumentStatement>(a)) { anyNamed = true; break; }
        }
        if (!anyNamed) {
            auto evaluated = evaluateArguments(scope);
            if (evaluated.size() != args.size()) {
                // An argument failed to evaluate and already reported its error. Trying each overload below
                // would express (and report) the same argument again, so stop here.
                DEBUG_LOG("[Call] Argument evaluation failed while ranking overloads.");
                return nullptr;
            }
            if (evaluated.size() == args.size()) {
                auto isExact = [&](const std::shared_ptr<Expression>& o) {
                    auto fe = std::dynamic_pointer_cast<FunctionExpression>(o);
                    if (!fe) return false;
                    std::vector<std::shared_ptr<FunctionInputExpression>> ps;
                    for (const auto& p : fe->getParameters()) {
                        if (auto c = std::dynamic_pointer_cast<FunctionInputExpression>(p)) ps.push_back(c);
                    }
                    if (ps.size() != evaluated.size()) return false;
                    for (size_t i = 0; i < ps.size(); ++i) {
                        if (ps[i]->isVariadic || !evaluated[i] || !evaluated[i]->getType() || !ps[i]->getType()) return false;
                        if (canonicalTypeSpelling(evaluated[i]->getType()->toString()) !=
                            canonicalTypeSpelling(ps[i]->getType()->toString())) return false;
                    }
                    return true;
                };
                // Next, prefer overloads whose parameter types the arguments can actually bind to. Without
                // this the first registered candidate is tried first, and its failed bind is reported as a
                // hard error even though a later overload (`readFile(char*, u64*)` in Vulkan.os vs
                // `readFile(char*, Str.String*)` in IO.os) would have matched. Candidates that fail this
                // check are not dropped, only tried last, so a call that only matches through argument
                // coercion behaves as before.
                auto isCompatible = [&](const std::shared_ptr<Expression>& o) {
                    auto fe = std::dynamic_pointer_cast<FunctionExpression>(o);
                    if (!fe) return false;
                    std::vector<std::shared_ptr<FunctionInputExpression>> ps;
                    for (const auto& p : fe->getParameters()) {
                        if (auto c = std::dynamic_pointer_cast<FunctionInputExpression>(p)) ps.push_back(c);
                    }
                    for (size_t i = 0; i < evaluated.size() && i < ps.size(); ++i) {
                        if (ps[i]->isVariadic) break;
                        if (!evaluated[i] || !evaluated[i]->getType() || !ps[i]->getType()) continue;
                        if (!bindsToReferenceReferent(evaluated[i]->getType(), ps[i]->getType()) &&
                            !isDerivedToBasePointerInScope(evaluated[i]->getType(), ps[i]->getType(), scope) &&
                            !isSameOrCastableToAliased(evaluated[i]->getType(), ps[i]->getType())) return false;
                    }
                    return true;
                };
                // Rank candidates: tier (exact < compatible < other) decides first. Among equally good
                // candidates, prefer one declared in the caller's own module (enclosing scope 'Json.newNull' ->
                // module 'Json', candidate 'Json.alloc' -> module 'Json'). Without this, two modules that
                // both declare `alloc(int)` tie and registration order wins (util.os's `U.alloc` was picked
                // for calls made inside Json.os).
                auto modulePrefix = [](const std::string& n) -> std::string {
                    const size_t d = n.rfind('.');
                    return d == std::string::npos ? std::string() : n.substr(0, d);
                };
                auto endsWith = [](const std::string& s, const std::string& suffix) {
                    return s.size() >= suffix.size() &&
                           s.compare(s.size() - suffix.size(), suffix.size(), suffix) == 0;
                };
                // The scope a call is evaluated in is often a nested block (an `if`/`while` body), whose
                // name carries no module. Collect the module prefix of every enclosing scope up the parent
                // chain; the enclosing function scope ('Json.parseValue') contributes 'Json'.
                std::vector<std::string> callerModules;
                for (auto s = scope; s; s = s->getParent()) {
                    const std::string mp = modulePrefix(s->getName());
                    if (!mp.empty()) callerModules.push_back(mp);
                }
                auto sameModule = [&](const std::string& a, const std::string& b) {
                    if (a.empty() || b.empty()) return false;
                    return a == b || endsWith(a, "." + b) || endsWith(b, "." + a); // 'V.Json' vs 'Json'
                };

                struct Ranked { std::shared_ptr<Expression> fn; int tier; bool own; };
                std::vector<Ranked> ranked;
                ranked.reserve(ordered.size());
                for (const auto& o : ordered) {
                    int tier = isExact(o) ? 0 : (isCompatible(o) ? 1 : 2);
                    // A string literal given to a pointer-to-class parameter (`Str.String*`) is tried last: coercing
                    // retypes the shared literal node, and the failed attempt is reported as a hard error even
                    // though a `char*` overload would have matched.
                    if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(o)) {
                        std::vector<std::shared_ptr<FunctionInputExpression>> ps;
                        for (const auto& p : fe->getParameters()) {
                            if (auto c = std::dynamic_pointer_cast<FunctionInputExpression>(p)) ps.push_back(c);
                        }
                        for (size_t i = 0; i < args.size() && i < ps.size(); ++i) {
                            if (!std::dynamic_pointer_cast<StringLiteral>(args[i])) continue;
                            auto pt = ps[i]->getType();
                            auto pointee = (pt && pt->isPointer()) ? pt->getPointeeType() : nullptr;
                            if (pointee && !(pointee->isChar(8) || pointee->isString(8) ||
                                             pointee->getKind() == Kind::UInt8 || pointee->getKind() == Kind::Int8)) {
                                tier = 3;
                                break;
                            }
                        }
                    }
                    bool own = false;
                    if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(o)) {
                        const std::string candModule = modulePrefix(fe->name);
                        for (const auto& cm : callerModules) {
                            if (sameModule(cm, candModule)) { own = true; break; }
                        }
                    }
                    ranked.push_back({o, tier, own});
                }
                std::stable_sort(ranked.begin(), ranked.end(), [](const Ranked& a, const Ranked& b) {
                    if (a.tier != b.tier) return a.tier < b.tier;
                    return a.own && !b.own;
                });
                for (size_t i = 0; i < ranked.size(); ++i) ordered[i] = ranked[i].fn;
            }
        }
    }

    for (auto& overload : ordered) {
        auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(overload);
        if (!funcExpr) {
            DEBUG_LOG("[Call] Skipping non-function overload.");
            continue;
        }
        
        DEBUG_LOG("[Call] Checking if the overload '" + funcExpr->mangledName + "' (" + funcExpr->name + ") is the required overload.");
        
        auto paramList = funcExpr->getParameters();
        std::vector<std::shared_ptr<FunctionInputExpression>> inputParams;
        for (const auto& param : paramList) {
            auto casted = std::dynamic_pointer_cast<FunctionInputExpression>(param);
            if (!casted) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Check parameter definitions\n"
                                       "2. Verify function signature\n"
                                       "3. Ensure correct type casting";
                console.reportError(
                    Console::INTERNAL_ERROR,
                    "Failed to cast parameter to FunctionInputExpression",
                    suggestion,
                    this->getSpan()
                );
                continue;
            }
            inputParams.push_back(casted);
        }
        
        // With several overloads, skip the ones whose shape cannot accept this call (unknown named
        // argument, too many/few positional arguments). Without this, matchArgumentsToParameters
        // reports a hard error for every non-matching candidate even when a later overload matches.
        if (overloads.size() > 1) {
            std::unordered_set<std::string> paramNames, namedGiven;
            bool hasVariadic = false;
            for (const auto& ip : inputParams) {
                paramNames.insert(ip->name);
                if (ip->isVariadic) hasVariadic = true;
            }
            size_t positionalGiven = 0;
            bool shapeOk = true;
            for (const auto& a : args) {
                if (auto na = std::dynamic_pointer_cast<ArgumentStatement>(a)) {
                    if (!paramNames.count(na->getName())) { shapeOk = false; break; }
                    namedGiven.insert(na->getName());
                } else {
                    positionalGiven++;
                }
            }
            if (shapeOk) {
                size_t freeParams = 0, requiredFree = 0;
                for (const auto& ip : inputParams) {
                    if (ip->isVariadic || namedGiven.count(ip->name)) continue;
                    freeParams++;
                    // defaultValue is never null (a parameter without a default holds a null placeholder), so ask hasDefault.
                    if (!ip->hasDefault && ip->name != "this") requiredFree++;
                }
                if ((!hasVariadic && positionalGiven > freeParams) || positionalGiven < requiredFree) {
                    shapeOk = false;
                }
            }
            if (!shapeOk) {
                DEBUG_LOG("[Call] Overload '" + funcExpr->mangledName + "' skipped: argument shape does not fit.");
                continue;
            }
        }

        // Coerce argument types and evaluate
        g_coerceScope = scope;
        coerceArgumentTypes(inputParams);
        g_coerceScope = nullptr;
        auto evaluatedArgs = evaluateArguments(scope);
        if (evaluatedArgs.size() != args.size()) {
            // An argument failed to evaluate (already reported). No overload can match.
            DEBUG_LOG("[Call] Argument evaluation failed while resolving '" + callee + "'.");
            return nullptr;
        }
        
        if (matchArgumentsToParameters(evaluatedArgs, inputParams, scope)) {
            DEBUG_LOG("[Call] ✅ Matched overload: using mangled name '" + funcExpr->mangledName + "'");
            return funcExpr;
        } else {
            DEBUG_LOG("[Call] ❌ Overload '" + funcExpr->mangledName + "' did not match.");
        }
    }
    
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Check function signature for '%s'\n"
        "2. Verify parameter types match\n"
        "3. Ensure correct argument count",
        callee.c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("No matching overload found for '%s'", callee.c_str()),
        suggestion,
        this->getSpan()
    );
    return nullptr;
}

void Call::coerceArgumentTypes(const std::vector<std::shared_ptr<FunctionInputExpression>>& inputParams) {
    std::unordered_set<std::string> providedParams;
    size_t positionalArgIndex = 0;
    
    for (const auto& param : inputParams) {
        const std::string& paramName = param->name;
        std::shared_ptr<Statement> matchingArg;
        
        // Find matching argument (named first, then positional)
        for (const auto& arg : args) {
            if (auto namedArg = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
                if (namedArg->getName() == paramName) {
                    matchingArg = namedArg->value;
                    providedParams.insert(paramName);
                    break;
                }
            }
        }
        
        if (!matchingArg && positionalArgIndex < args.size()) {
            matchingArg = args[positionalArgIndex++];
        }
        
        if (matchingArg) {
            if (param->getType() && param->getType()->isReference()) continue;   // T& takes the address later
            // `can implicit as T`: stamping T on the argument would make a user value look like a T, and the
            // conversion would never be seen. Learn the argument's real type on a clone and leave it untouched.
            if (g_anyImplicitConversion && g_coerceScope && param->getType() && !param->getType()->isPointer() &&
                !std::dynamic_pointer_cast<FunctionDeclaration>(matchingArg)) {
                auto probeScope = g_coerceScope->createChildScope("temp");
                auto argClone = matchingArg->clone();
                extendContextOf(argClone);
                auto probe = argClone->express(probeScope);
                if (probe && hasImplicitConversion(g_coerceScope, probe->getType(), param->getType())) continue;
            }
            // v50: an argument bound to an interface pointer `I*` keeps its OWN type (a variable `c` of type `Circle*`
            // must not be stamped `* Shape`, or the upcast is never seen). Null literals still take the parameter type.
            if (auto ifacePt = param->getType(); ifacePt && ifacePt->isPointer()) {
                auto ifaceU = std::dynamic_pointer_cast<UserDefinedType>(ifacePt->getPointeeType());
                if (ifaceU && isInterfaceName(ifaceU->name) &&
                    !std::dynamic_pointer_cast<Null>(matchingArg) && !std::dynamic_pointer_cast<Nullptr>(matchingArg)) {
                    continue;
                }
            }
            // A lambda argument keeps its own types: stamping the parameter's function type on it would retype the
            // expressions inside its body (`apply((x: int) => int { return x * 2; }, 4)`).
            if (auto typedArg = std::dynamic_pointer_cast<TypedStatement>(matchingArg);
                typedArg && !std::dynamic_pointer_cast<FunctionDeclaration>(matchingArg)) {
                DEBUG_LOG("Coercing matching arg's type");
                typedArg->setType(param->getType());
                typedArg->setRootType(param->getType());
                DEBUG_LOG("[Call] Coerced argument to match parameter '" + paramName + 
                          "': " + param->getType()->toString());
            }
        }
    }
}

std::vector<std::shared_ptr<FunctionInputExpression>> Call::evaluateArguments(SymbolTableType scope) {
    std::vector<std::shared_ptr<FunctionInputExpression>> evaluatedArgs;
    
    for (const auto& arg : args) {
        std::shared_ptr<Expression> result;
        if (auto argStatement = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
            result = argStatement->value ? argStatement->value->express(scope) : nullptr;
            if (!result || !result->getType()) {
                // The argument already reported its own error. An empty result tells the caller
                // (size != args.size()) that evaluation failed, instead of dereferencing null.
                return {};
            }
            DEBUG_LOG("[Call] Evaluated a named argument '" + argStatement->getName() + "'.");
            auto inputExpr = std::make_shared<FunctionInputExpression>(argStatement->getName(), result->getType(), result);
            evaluatedArgs.push_back(inputExpr);
        } else {
            result = arg ? arg->express(scope) : nullptr;
            if (!result || !result->getType()) {
                return {};
            }
            DEBUG_LOG("[Call] Evaluated an unamed argument " + result->toString());
            auto inputExpr = std::make_shared<FunctionInputExpression>("", result->getType(), result);
            evaluatedArgs.push_back(inputExpr);
        }
        
        if (auto typed = std::dynamic_pointer_cast<TypedStatement>(arg)) {
            DEBUG_LOG("[Call] Evaluated argument has type: " + (typed->getType() ? typed->getType()->toString() : std::string("<null>")) + "'.");
        }
    }
    
    return evaluatedArgs;
}

std::string Call::getEvaluatedCalleeName(std::shared_ptr<Expression> called, const std::string& contextualName) {
    if (auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(called)) {
        return funcExpr->mangledName;
    }
    return contextualName;
}

bool Call::processArguments(
    const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
    SymbolTableType localScope,
    SymbolTableType scope,
    std::vector<std::shared_ptr<Expression>>& collectedArgs) {
    
    std::unordered_set<std::string> providedParams;
    size_t positionalArgIndex = 0;
    size_t namedArgsCount = 0;
    
    DEBUG_LOG("[Call] Processing " + std::to_string(args.size()) + " arguments");
    
    // First pass: named arguments
    if (!processNamedArguments(parameters, localScope, scope, providedParams, namedArgsCount, collectedArgs)) {
        return false;
    }
    
    // Second pass: positional arguments and defaults
    if (!processPositionalArguments(parameters, localScope, scope, providedParams, positionalArgIndex, namedArgsCount, collectedArgs)) {
        return false;
    }
    
    return true;
}

bool Call::processNamedArguments(
    const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
    SymbolTableType localScope,
    SymbolTableType scope,
    std::unordered_set<std::string>& providedParams,
    size_t& namedArgsCount,
    std::vector<std::shared_ptr<Expression>>& collectedArgs) {
    
    // Initialize collectedArgs with nullptrs for all parameters
    size_t totalArgsSize;
    if (args.size() > parameters.size()) {
        totalArgsSize = args.size();
    } else {
        totalArgsSize = parameters.size();
    }

    collectedArgs.resize(totalArgsSize, nullptr);
    
    for (const auto& arg : args) {
        if (auto namedArg = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
            namedArgsCount++;
            const std::string& paramName = namedArg->getName();
            DEBUG_LOG("[Call] Processing named argument '" + paramName + "'");
            
            int paramIndex = -1;
            for (int i = 0; i < parameters.size(); i++) {
                if (parameters[i]->name == paramName) {
                    paramIndex = i;
                    break;
                }
            }
            
            if (paramIndex == -1) {
                std::string availableParams;
                for (const auto& param : parameters) {
                    availableParams += " - " + param->name + "\n";
                }
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Check parameter name spelling\n"
                    "2. Available parameters:\n%s"
                    "3. Verify function signature",
                    availableParams.c_str()
                );
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    Console::formatString("Unknown parameter '%s' for callable '%s'", 
                        paramName.c_str(), callee.c_str()),
                    suggestion,
                    namedArg->getSpan()
                );
                return false;
            }
            
            auto param = parameters[paramIndex];
            if (auto typed = std::dynamic_pointer_cast<TypedStatement>(namedArg->value);
                typed && !std::dynamic_pointer_cast<FunctionDeclaration>(namedArg->value)) {
                if (!param->getType()->isReference()) typed->setType(param->getType());
                DEBUG_LOG("[Call] Set type for named argument '" + paramName + "' to '" + param->getType()->toString() + "'.");
            }
            
            auto evaluated = namedArg->value ? namedArg->value->express(scope) : nullptr;
            if (!evaluated) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Verify argument expression is valid\n"
                                       "2. Check for proper initialization\n"
                                       "3. Add debug output for argument value";
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Failed to evaluate named argument '%s'", 
                        paramName.c_str()),
                    suggestion,
                    namedArg->getSpan()
                );
                return false;
            }
            // `T&` parameter: pass the object's address (same rule as for positional arguments).
            if (auto addr = bindToReferenceParameter(namedArg->value, evaluated, param->getType(), scope, namedArg->getSpan())) {
                evaluated = addr;
            }
            localScope->set(paramName, evaluated);
            collectedArgs[paramIndex] = evaluated;
            providedParams.insert(paramName);
            DEBUG_LOG("[Call] Set named parameter '" + paramName + "' in local scope with value '" + 
                      evaluated->toString() + "' type '" + evaluated->getType()->toString() + "'.");
        }
    }
    
    return true;
}

bool Call::processPositionalArguments(
    const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
    SymbolTableType localScope,
    SymbolTableType scope,
    const std::unordered_set<std::string>& providedParams,
    size_t& positionalArgIndex,
    size_t namedArgsCount,
    std::vector<std::shared_ptr<Expression>>& collectedArgs) 
{
    for (int i = 0; i < parameters.size(); i++) {
        auto& param = parameters[i];
        std::string paramName = param->name;

        // Skip parameters that were provided by name
        if (providedParams.count(paramName)) {
            continue;
        }

        // Handle variadic parameters
        if (param->isVariadic) {
            // Only the variadic path needs the concrete function; resolve it lazily here
            // instead of re-running overload resolution (and re-evaluating every argument)
            // for every call.
            auto called = findCallable(callee, scope);
            if (!called) {
                called = scope->get(callee);
            }
            if (!called) {
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    Console::formatString("Function or type '%s' not found", callee.c_str()),
                    "To resolve this:\n"
                    "1. Verify function is defined\n"
                    "2. Check for correct scope or namespace\n"
                    "3. Ensure proper import or module inclusion",
                    this->getSpan()
                );
                return false;
            }
            auto calledFunc = std::dynamic_pointer_cast<FunctionExpression>(called);
            if (!handleVariadicParameter(parameters, localScope, scope, i, positionalArgIndex, calledFunc, collectedArgs)) {
                return false;
            }
            // After handling variadic, we're done with positional args
            break;
        }

        // Handle regular positional arguments
        if (positionalArgIndex < args.size()) {
            if (!processRegularPositionalArgument(args[positionalArgIndex], param, 
                                               localScope, scope, positionalArgIndex, i, collectedArgs)) {
                return false;
            }
            positionalArgIndex++;
        } 
        else if (paramName == "this" && scope->get("this") && (!expr || std::dynamic_pointer_cast<GetVariable>(expr)) &&
                 [&]() {
                     // A bare method call inside a method (`b = area();`) reached here with no receiver argument: the receiver is
                     // the enclosing `this`. Without this the hidden `this` parameter fell back to a null default.
                     auto self = std::make_shared<GetVariable>("this");
                     self->setSpan(this->getSpan());
                     auto selfExpr = self->express(scope);
                     if (!selfExpr) return false;
                     localScope->set(paramName, selfExpr);
                     collectedArgs[i] = selfExpr;
                     return true;
                 }()) {
            DEBUG_LOG("[Call] Receiver of a bare method call: the enclosing 'this'");
        }
        else if (param->defaultValue) {
            DEBUG_LOG("[Call] Using default value for parameter '" + paramName + "'");
            localScope->set(paramName, param->defaultValue);
            collectedArgs[i] = param->defaultValue;
        } 
        else {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide a value for parameter '%s'\n"
                "2. Check function signature\n"
                "3. Consider using a default value",
                paramName.c_str()
            );
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Missing required argument for parameter '%s'", 
                    paramName.c_str()),
                suggestion,
                this->getSpan()
            );
            return false;
        }
    }

    // Check for extra arguments (only if no variadic parameter consumed them)
    // Named arguments are matched by name in the first pass and never advance positionalArgIndex,
    // so count them as consumed (otherwise an all-named call reports every argument as extra).
    if (positionalArgIndex + namedArgsCount < args.size() && 
        !(parameters.size() > 0 && parameters.back()->isVariadic)) {
        std::string expectedParams;
        for (const auto& param : parameters) {
            expectedParams += " - " + param->name + "\n";
        }
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check number of arguments required\n"
            "2. Expected parameters:\n%s"
            "3. Verify function signature",
            expectedParams.c_str()
        );
        console.reportError(
            Console::SEMANTIC_ERROR,
            Console::formatString("Too many arguments provided to '%s'", callee.c_str()),
            suggestion,
            this->getSpan()
        );
        return false;
    }

    return true;
}

bool Call::handleVariadicParameter(
    const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
    SymbolTableType localScope,
    SymbolTableType scope,
    int& i,
    size_t& positionalArgIndex,
    std::shared_ptr<FunctionExpression> calledFunc,
    std::vector<std::shared_ptr<Expression>>& collectedArgs) 
{
    if (!calledFunc) {
        console.reportError(
            Console::INTERNAL_ERROR,
            Console::formatString("Variadic call to '%s' did not resolve to a function", callee.c_str()),
            "Check that the callee is a declared function",
            this->getSpan()
        );
        return false;
    }

    // Verify this is actually a variadic parameter
    if (i >= parameters.size() || !parameters[i]->isVariadic) {
        std::string suggestion = "To resolve this:\n"
                               "1. Verify variadic parameter declaration\n"
                               "2. Check function signature\n"
                               "3. Ensure correct parameter index";
        console.reportError(
            Console::INTERNAL_ERROR,
            "Invalid variadic parameter access",
            suggestion,
            this->getSpan()
        );
        return false;
    }

    auto& variadicParam = parameters[i];
    std::string paramName = variadicParam->name;
    DEBUG_LOG("[Call] Handling variadic parameter '" + paramName + "'");

    // Get the expected element type (for arrays, get the element type)
    auto expectedType = variadicParam->getType();
    if (expectedType->isArray()) {
        expectedType = expectedType->getBasePointeeType();
    }

    std::vector<std::shared_ptr<Expression>> variadicArgs;
    int varArgsCount = 0;

    // Collect all remaining arguments
    while (positionalArgIndex < args.size()) {
        auto arg = args[positionalArgIndex];
        
        // Error if named arguments appear in variadic section
        if (auto namedArg = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Place named arguments before variadic arguments\n"
                "2. Check argument order\n"
                "3. Verify function signature for '%s'",
                callee.c_str()
            );
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Named argument '%s' cannot appear after variadic arguments", 
                    namedArg->getName().c_str()),
                suggestion,
                namedArg->getSpan()
            );
            positionalArgIndex++;
            continue;
        }

        // Evaluate the argument
        auto value = arg->express(scope);
        if (!value || value->getType()->isInvalid()) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Verify argument expression is valid\n"
                                   "2. Check for proper initialization\n"
                                   "3. Add debug output for argument value";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Invalid value in variadic argument",
                suggestion,
                arg->getSpan()
            );
            positionalArgIndex++;
            continue;
        }
        
        // Check type compatibility
        // if (!Type::isSameOrCastableTo(value->getType(), expectedType)) {
        //     std::string suggestion = Console::formatString(
        //         "To resolve this:\n"
        //         "1. Check type requirements\n"
        //         "2. Available conversions:\n"
        //         " - Explicit cast: `(%s)value`\n"
        //         " - Conversion method: `value.to_%s()`\n"
        //         "3. Verify source type implements required traits",
        //         expectedType->toString().c_str(),
        //         expectedType->toString().c_str()
        //     );
        //     console.reportError(
        //         Console::TYPE_ERROR,
        //         Console::formatString("Variadic argument type '%s' does not match expected type '%s'", 
        //             value->getType()->toString().c_str(), expectedType->toString().c_str()),
        //         suggestion,
        //         arg->getSpan()
        //     );
        //     positionalArgIndex++;
        //     continue;
        // }
        
        variadicArgs.push_back(value);
        varArgsCount++;
        positionalArgIndex++;
    }

    // Add all variadic arguments to collected args
    for (auto& varArg : variadicArgs) {
        collectedArgs[i] = varArg;
        i++;
    }

    // For external functions, we just pass the arguments directly
    if (calledFunc->isExtern) {
        // Store the variadic arguments directly in the scope
        for (size_t j = 0; j < variadicArgs.size(); j++) {
            localScope->set(paramName + "_" + std::to_string(j), variadicArgs[j]);
        }
    } 
    else {
        // For non-extern functions, create an array value
        // auto arrayType = Type::createArrayType(expectedType);
        // auto arrayValue = std::make_shared<ArrayExpression>(
        //     arrayType, variadicArgs, /* isVariadic */ true);
        // localScope->set(paramName, arrayValue);

        // // Store count if needed
        // if (!calledFunc->isIntrinsic) {
        //     auto argsCountExpr = std::make_shared<Integer<int>>(varArgsCount);
        //     localScope->set(paramName + "_count", argsCountExpr);
        // }

        // Packing is not implemented, so extra arguments would be silently dropped. Fail loudly instead.
        if (!variadicArgs.empty()) {
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString(
                    "Variadic arguments are not supported yet for '%s': %zu extra argument(s) would be dropped. "
                    "Only extern functions can take '...'.",
                    callee.c_str(), variadicArgs.size()),
                "To resolve this:\n"
                "1. Pass a List<T> parameter instead of '...'\n"
                "2. Or declare the function as extern \"C\" if it is a C varargs function",
                this->getSpan()
            );
            return false;
        }
    }

    DEBUG_LOG("[Call] Bound variadic parameter '" + paramName + "' with " + 
              std::to_string(variadicArgs.size()) + " arguments");
    
    return true;
}

bool Call::processRegularPositionalArgument(
    std::shared_ptr<Statement> arg,
    std::shared_ptr<FunctionInputExpression> param,
    SymbolTableType localScope,
    SymbolTableType scope,
    size_t& positionalArgIndex,
    int paramIndex,
    std::vector<std::shared_ptr<Expression>>& collectedArgs)
{
    // The argument may be a synthesized node (e.g. the implicit 'this') with no span
    auto reportSpan = arg->getSpan();
    if (reportSpan.start.line == static_cast<decltype(reportSpan.start.line)>(-1)) {
        reportSpan = this->getSpan();
    }

    // Error if named arguments appear in positional section
    if (std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
        std::string suggestion = "To resolve this:\n"
                               "1. Place named arguments before positional arguments\n"
                               "2. Check argument order\n"
                               "3. Verify function signature";
        console.reportError(
            Console::SEMANTIC_ERROR,
            "Positional argument after named argument is not allowed",
            suggestion,
            reportSpan
        );
        return false;
    }

    // Evaluate the argument
    auto value = arg->express(scope);
    if (!value || value->getType()->isInvalid()) {
        std::string suggestion = "To resolve this:\n"
                               "1. Verify argument expression is valid\n"
                               "2. Check for proper initialization\n"
                               "3. Add debug output for argument value";
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Invalid argument for parameter '%s'", 
                param->name.c_str()),
            suggestion,
            reportSpan
        );
        return false;
    }

    // C2b: `T*` passed where `I*` is expected and T promises I: build the fat pointer (same as `x as I*`).
    if (isInterfaceUpcastPointer(value->getType(), param->getType())) {
        auto upcast = std::make_shared<CastExpression>(value, param->getType());
        upcast->setSpan(reportSpan);
        localScope->set(param->name, upcast);
        collectedArgs[paramIndex] = upcast;
        return true;
    }

    // `T&` parameter: a plain T value is accepted (its address is taken below). Only an exactly matching
    // referent type is added here, so existing conversions behave as before.
    const bool bindsToReferent = bindsToReferenceReferent(value->getType(), param->getType()) ||
                                 referenceBindsToThisPointer(value->getType(), param->getType()) ||
                                 isDerivedToBasePointerInScope(value->getType(), param->getType(), scope);

    // `can implicit as T`: a user value passed where a T is expected is converted by calling the hook on it.
    if (!bindsToReferent && !isSameOrCastableToAliased(value->getType(), param->getType()) &&
        hasImplicitConversion(scope, value->getType(), param->getType())) {
        auto access = std::make_shared<MemberAccess>(arg->clone(), "operator" + castHookSuffix(param->getType(), true));
        access->setArguments({});
        access->setSpan(reportSpan);
        auto converted = access->express(scope);
        if (!converted || !converted->getType()) return false;
        if (!Type::isSame(converted->getType(), param->getType())) {
            console.reportError(Console::TYPE_ERROR,
                "The implicit conversion of '" + value->getType()->toString() + "' to '" + param->getType()->toString() +
                "' returns '" + converted->getType()->toString() + "'",
                "To resolve this:\n1. Make `can implicit as " + param->getType()->toString() + "` return exactly that type",
                reportSpan);
            return false;
        }
        localScope->set(param->name, converted);
        collectedArgs[paramIndex] = converted;
        return true;
    }

    // C2b: a user type passed to `I*` without promising I gets the interface message, not the generic mismatch.
    if (!bindsToReferent && value->getType() && value->getType()->isPointer() && param->getType() && param->getType()->isPointer()) {
        auto fromU = std::dynamic_pointer_cast<UserDefinedType>(value->getType()->getPointeeType());
        auto toU = std::dynamic_pointer_cast<UserDefinedType>(param->getType()->getPointeeType());
        if (fromU && toU && isInterfaceName(toU->name) && !isInterfaceName(fromU->name) && !typePromisesInterface(fromU->name, toU->name)) {
            console.reportError(Console::TYPE_ERROR,
                "Type '" + fromU->name + "' does not promise interface '" + toU->name + "'",
                "To resolve this:\n1. Add `" + fromU->name + " can " + toU->name + ";`\n2. Or pass a type that does", reportSpan);
            return false;
        }
    }

    // Check type compatibility
    if (!bindsToReferent && !isSameOrCastableToAliased(value->getType(), param->getType())) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check type requirements\n"
            "2. Available conversions:\n"
            " - Explicit cast: `(%s)value`\n"
            " - Conversion method: `value.to_%s()`\n"
            "3. Verify source type implements required traits",
            param->getType()->toString().c_str(),
            param->getType()->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            bindMismatchMessage(value->getType()->toString(), param->name, value->getType(), param->getType()),
            suggestion,
            reportSpan
        );
        return false;
    }

    // `T&` parameter: the caller passes the object itself, the callee receives its address.
    if (auto addr = bindToReferenceParameter(arg, value, param->getType(), scope, reportSpan)) {
        value = addr;
    }

    // Store in scope and collected args
    localScope->set(param->name, value);
    collectedArgs[paramIndex] = value;
    DEBUG_LOG("[Call] Set positional argument for '" + param->name + "' with value '" + 
              value->toString() + "' and type '" + value->getType()->toString() + "'.");

    return true;
}

std::shared_ptr<Expression> Call::createCallExpression(
    const std::string& evaluatedCallee,
    const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
    SymbolTableType localScope,
    std::shared_ptr<Expression> called,
    const std::vector<std::shared_ptr<Expression>>& collectedArgs) {
    
    DEBUG_LOG("[Call] Creating CallExpression with " + std::to_string(collectedArgs.size()) + " collected arguments");
    
    // Use collected args directly instead of processing parameters
    std::vector<std::shared_ptr<Expression>> finalArgs = collectedArgs;
    
    if (auto fn = std::dynamic_pointer_cast<FunctionExpression>(called)) {
        // Rule 3: no manual allocation inside `safe`. Matched on the resolved function (an extern, or anything in
        // CMem), so a method such as `list.free()` is not affected.
        const size_t dot = fn->name.rfind('.');
        const std::string base = dot == std::string::npos ? fn->name : fn->name.substr(dot + 1);
        const bool allocator = base == "malloc" || base == "calloc" || base == "realloc" || base == "free";
        if (allocator && (fn->isExtern || fn->name.rfind("CMem.", 0) == 0) && SafeRegions::contains(this->getSpan())) {
            console.reportError(Console::TYPE_ERROR, "Raw '" + base + "' is not allowed inside `safe`",
                "To resolve this:\n1. Use `new` / `delete`, an arena, or a List<T>\n"
                "2. Or move this code out of the safe block or function",
                this->getSpan());
        }
        DEBUG_LOG("[Call] Returning CallExpression for '" + evaluatedCallee + "' with " + 
                  std::to_string(finalArgs.size()) + " args");
        auto callExpr = std::make_shared<CallExpression>(evaluatedCallee, finalArgs, type);
        callExpr->setSpan(this->getSpan());
        return callExpr;
    }

        // Function-pointer local (let tf = ... ; tf(v)): the callee is a local
    // variable whose type is a FunctionType, not a declared FunctionExpression.
    // Set functionTypeName so codegen looks up "*<callee>" in the active scope.
    if (!std::dynamic_pointer_cast<FunctionExpression>(called)) {
        auto callable = std::dynamic_pointer_cast<TypedStatement>(called);
        if (callable && callable->getType() &&
            (callable->getType()->isFunction() ||
             (callable->getType()->isPointer() &&
              callable->getType()->getPointeeType() &&
              callable->getType()->getPointeeType()->isFunction()))) {
            auto fpCall = std::make_shared<CallExpression>(evaluatedCallee, finalArgs, type);
            fpCall->functionTypeName = evaluatedCallee;
            fpCall->setSpan(this->getSpan());
            return fpCall;
        }
    }
    
    // Handle constructor calls
    // An unnamed constructor call (e.g. `this.field = Type(1, 2)`) still needs somewhere to
    // construct the object. With an empty instance name the IR generator treats it as a plain
    // function call and fails with "Callable 'Type' not found", so give it a temporary name.
    static int anonymousConstructorCounter = 0;
    const std::string ctorInstanceName = instanceName.empty()
        ? "__ctor_tmp_" + evaluatedCallee + "_" + std::to_string(anonymousConstructorCounter++)
        : instanceName;
    auto instanceConstructor = std::make_shared<CallExpression>(evaluatedCallee, ctorInstanceName, finalArgs);
    // Without a type, the constructed value can't be used as a field default or an assigned value
    instanceConstructor->type = type;
    int index = 0;
    for (const auto& param : parameters) {
        if (index < finalArgs.size()) {
            auto instanceMember = std::make_shared<MemberExpression>(
                param->getName(),
                param->getType(),
                finalArgs[index]
            );
            instanceConstructor->members.push_back(instanceMember);
        }
        index++;
    }
    
    instanceConstructor->setSpan(this->getSpan());

    // `let r = T(args)` is parsed as a Call carrying the instance name. Register it here, in the
    // enclosing scope, or later uses of `r` fail with "Symbol 'r' could not be resolved".
    if (!instanceName.empty()) {
        // localScope is the temporary "call_<callee>" child scope used for argument processing;
        // the variable must live in its parent, the scope the `let` appears in.
        auto scope = localScope->getParent() ? localScope->getParent() : localScope;
        if (!instanceConstructor->type || instanceConstructor->type->isInvalid()) {
            if (auto t = scope->getType(evaluatedCallee)) instanceConstructor->type = t;
        }
        scope->setVariable(instanceName, instanceConstructor);
    }
    return instanceConstructor;
}

// Keep existing methods unchanged
std::string Call::resolveFunctionOverload(
    const std::string& calleeName,
    const std::vector<std::shared_ptr<Statement>>& args,
    const SymbolTableType& scope)
{
    DEBUG_LOG("[OverloadResolver] Resolving overload for '" + calleeName + "'");
    auto overloads = scope->getOverloads(calleeName);

    if (overloads.empty()) {
        DEBUG_LOG("[OverloadResolver] No overloads found for '" + calleeName + "'");
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify function '%s' is defined\n"
            "2. Check for correct scope or namespace\n"
            "3. Ensure proper import or module inclusion",
            calleeName.c_str()
        );
        console.reportError(
            Console::SEMANTIC_ERROR,
            Console::formatString("No overloads found for '%s'", calleeName.c_str()),
            suggestion
        );
        return "";
    }

    for (const auto& overload : overloads) {
        auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(overload);
        if (!funcExpr) {
            DEBUG_LOG("[OverloadResolver] Skipping non-function overload for '" + calleeName + "'");
            continue;
        }

        auto paramList = funcExpr->getParameters();
        std::vector<std::shared_ptr<FunctionInputExpression>> inputParams;
        for (const auto& param : paramList) {
            auto casted = std::dynamic_pointer_cast<FunctionInputExpression>(param);
            if (!casted) {
                std::string suggestion = "To resolve this:\n"
                                       "1. Check parameter definitions\n"
                                       "2. Verify function signature\n"
                                       "3. Ensure correct type casting";
                console.reportError(
                    Console::INTERNAL_ERROR,
                    Console::formatString("Failed to cast parameter to FunctionInputExpression for '%s'", 
                        funcExpr->mangledName.c_str()),
                    suggestion
                );
                continue;
            }
            inputParams.push_back(casted);
        }

        std::vector<std::shared_ptr<FunctionInputExpression>> evaluatedArgs;
        for (const auto& arg : args) {
            std::shared_ptr<Expression> result;
            if (auto namedArg = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
                result = namedArg->value->express(scope);
                if (!result) {
                    std::string suggestion = "To resolve this:\n"
                                           "1. Verify named argument '%s' is valid\n"
                                           "2. Check for proper initialization\n"
                                           "3. Add debug output for argument value";
                    console.reportError(
                        Console::RUNTIME_ERROR,
                        Console::formatString("Failed to evaluate named argument '%s' for '%s'", 
                            namedArg->getName().c_str(), calleeName.c_str()),
                        suggestion,
                        namedArg->getSpan()
                    );
                    continue;
                }
                evaluatedArgs.push_back(std::make_shared<FunctionInputExpression>(
                    namedArg->getName(), result->getType(), result));
            } else {
                result = arg->express(scope);
                if (!result) {
                    std::string suggestion = "To resolve this:\n"
                                           "1. Verify argument expression is valid\n"
                                           "2. Check for proper initialization\n"
                                           "3. Add debug output for argument value";
                    console.reportError(
                        Console::RUNTIME_ERROR,
                        Console::formatString("Failed to evaluate argument for '%s'", 
                            calleeName.c_str()),
                        suggestion,
                        arg->getSpan()
                    );
                    continue;
                }
                evaluatedArgs.push_back(std::make_shared<FunctionInputExpression>(
                    "", result->getType(), result));
            }
        }

        if (matchArgumentsToParameters(evaluatedArgs, inputParams, scope)) {
            DEBUG_LOG("[OverloadResolver] ✅ Match found: " + funcExpr->mangledName);
            return funcExpr->mangledName;
        } else {
            DEBUG_LOG("[OverloadResolver] ❌ Mismatch with: " + funcExpr->mangledName);
        }
    }

    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Check function signature for '%s'\n"
        "2. Verify argument types and count\n"
        "3. Ensure correct parameter order",
        calleeName.c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("No matching overload found for '%s'", calleeName.c_str()),
        suggestion
    );
    return "";
}

bool Call::matchArgumentsToParameters(
    const std::vector<std::shared_ptr<FunctionInputExpression>>& args,
    const std::vector<std::shared_ptr<FunctionInputExpression>>& params,
    SymbolTableType scope
) {
    DEBUG_LOG("[Call] Starting argument-to-parameter matching");

    std::unordered_set<std::string> matchedNames;
    std::unordered_map<std::string, std::shared_ptr<FunctionInputExpression>> namedArgs;
    std::vector<std::shared_ptr<FunctionInputExpression>> positionalArgs;

    // Separate named and positional args
    for (const auto& arg : args) {
        if (!arg->name.empty()) {
            DEBUG_LOG("[Call] Found named arg: " + arg->name);
            namedArgs[arg->name] = arg;
        } else {
            if (!arg->defaultValue->getRootType() || arg->defaultValue->getRootType()->isInvalid()) {
                arg->defaultValue->rootType = arg->defaultValue->getType();
            }
            DEBUG_LOG("[Call] Found positional arg at index: " + std::to_string(positionalArgs.size()) + 
                      " of kind '" + (arg->defaultValue->getRootType() ? arg->defaultValue->getRootType()->toString() : std::string("<null>")) + "'.");
            positionalArgs.push_back(arg);
        }
    }

    size_t positionalIndex = 0;

    for (const auto& param : params) {
        const std::string& paramName = param->name;
        std::shared_ptr<FunctionInputExpression> matchingArg;

        DEBUG_LOG("[Call] Matching parameter: " + paramName);

        if (param->isVariadic) {
            DEBUG_LOG("[Call] Parameter is variadic: " + paramName);
            while (positionalIndex < positionalArgs.size()) {
                auto arg = positionalArgs[positionalIndex];
                auto argType = ((!arg->defaultValue->getRootType() || arg->defaultValue->getRootType()->isInvalid()) ? 
                              arg->defaultValue->getType() : 
                              arg->defaultValue->getRootType());
                auto expectedType = param->getType()->isArray() ? param->getType()->getBasePointeeType() : param->getType();
                
                // if (!Type::isSameOrCastableTo(argType, expectedType)) {
                //     std::string suggestion = Console::formatString(
                //         "To resolve this:\n"
                //         "1. Check type requirements for variadic parameter\n"
                //         "2. Available conversions:\n"
                //         " - Explicit cast: `(%s)value`\n"
                //         " - Conversion method: `value.to_%s()`\n"
                //         "3. Verify source type implements required traits",
                //         expectedType->toString().c_str(),
                //         expectedType->toString().c_str()
                //     );
                //     console.reportError(
                //         Console::TYPE_ERROR,
                //         Console::formatString("Variadic argument type '%s' does not match expected type '%s' for parameter '%s'", 
                //             argType->toString().c_str(), expectedType->toString().c_str(), paramName.c_str()),
                //         suggestion
                //     );
                //     return false;
                // }
                positionalIndex++;
            }
            break;
        }

        if (namedArgs.count(paramName)) {
            matchingArg = namedArgs[paramName];
            matchedNames.insert(paramName);
            DEBUG_LOG("[Call] Matched named argument: " + paramName);
        } else if (positionalIndex < positionalArgs.size()) {
            matchingArg = positionalArgs[positionalIndex++];
            DEBUG_LOG("[Call] Matched positional argument to parameter '" + paramName + "'");
        } else if (param->hasDefault || paramName == "this") {
            DEBUG_LOG("[Call] No argument provided for '" + paramName + "', using default value");
            continue;
        } else {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide a value for parameter '%s'\n"
                "2. Check function signature\n"
                "3. Consider using a default value",
                paramName.c_str()
            );
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Missing required argument for parameter '%s'", 
                    paramName.c_str()),
                suggestion
            );
            return false;
        }

        auto matchingArgType = ((!matchingArg->defaultValue->getRootType() || matchingArg->defaultValue->getRootType()->isInvalid()) ? 
                               matchingArg->defaultValue->getType() : 
                               matchingArg->defaultValue->getRootType());
        
        if (!bindsToReferenceReferent(matchingArgType, param->getType()) &&
            !isDerivedToBasePointerInScope(matchingArgType, param->getType(), scope) &&
            !isSameOrCastableToAliased(matchingArgType, param->getType()) &&
            !hasImplicitConversion(scope, matchingArgType, param->getType())) {
            // C2b: a user type passed to `I*` without promising I gets the interface message (g03/g03b).
            if (matchingArgType->isPointer() && param->getType()->isPointer()) {
                auto fromU = std::dynamic_pointer_cast<UserDefinedType>(matchingArgType->getPointeeType());
                auto toU = std::dynamic_pointer_cast<UserDefinedType>(param->getType()->getPointeeType());
                if (fromU && toU && isInterfaceName(toU->name) && !isInterfaceName(fromU->name) &&
                    !typePromisesInterface(fromU->name, toU->name)) {
                    console.reportError(Console::TYPE_ERROR,
                        "Type '" + fromU->name + "' does not promise interface '" + toU->name + "'",
                        "To resolve this:\n1. Add `" + fromU->name + " can " + toU->name + ";`\n2. Or pass a type that does");
                    return false;
                }
            }
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits",
                param->getType()->toString().c_str(),
                param->getType()->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                bindMismatchMessage(matchingArgType->toString(), paramName, matchingArgType, param->getType()),
                suggestion
            );
            return false;
        }
    }

    for (const auto& [name, _] : namedArgs) {
        if (matchedNames.count(name) == 0) {
            std::string availableParams;
            for (const auto& param : params) {
                availableParams += " - " + param->name + "\n";
            }
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check parameter name spelling\n"
                "2. Available parameters:\n%s"
                "3. Verify function signature",
                availableParams.c_str()
            );
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Unused named argument '%s'", name.c_str()),
                suggestion
            );
            return false;
        }
    }

    if (positionalIndex < positionalArgs.size()) {
        std::string expectedParams;
        for (const auto& param : params) {
            expectedParams += " - " + param->name + "\n";
        }
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Check number of arguments required\n"
            "2. Expected parameters:\n%s"
            "3. Verify function signature",
            expectedParams.c_str()
        );
        console.reportError(
            Console::SEMANTIC_ERROR,
            "Too many positional arguments provided",
            suggestion
        );
        return false;
    }

    DEBUG_LOG("[Call] All arguments matched successfully");
    return true;
}

} // namespace Omniscript