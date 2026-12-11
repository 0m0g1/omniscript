#include "CallInternal.h"

namespace Omniscript {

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

}
