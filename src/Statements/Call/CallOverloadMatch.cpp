#include "CallInternal.h"

namespace Omniscript {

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
        callExpr->staticDispatch = staticDispatch;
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

}
