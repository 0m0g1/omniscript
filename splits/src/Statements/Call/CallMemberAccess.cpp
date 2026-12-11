#include "CallInternal.h"

namespace Omniscript {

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

}
