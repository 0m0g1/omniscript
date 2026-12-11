#include "CallInternal.h"

namespace Omniscript {
SymbolTableType g_coerceScope;                       // shared by all Call/*.cpp (was file-static)
}

namespace Omniscript {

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

}
