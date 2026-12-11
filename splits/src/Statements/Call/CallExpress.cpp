#include "CallInternal.h"

namespace Omniscript {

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

}
