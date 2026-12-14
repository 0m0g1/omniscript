#pragma once
#include <omniscript/Expressions/Expression.h>
#include <omniscript/Expressions/AggregateExpressions.h>
#include <omniscript/Expressions/FunctionInputExpression.h>

namespace Omniscript {
struct Callable : public virtual Expression {
    std::string mangledName;
    std::vector<std::shared_ptr<Expression>> parameters;
    bool isVarArg;

    Callable(
            const std::string& name,
            const std::string& mangledName,
            std::vector<std::shared_ptr<Expression>> params = {},
            bool isVarArg = false
        )
        : parameters(params), 
            isVarArg(isVarArg) {
        this->name = name;
        this->mangledName = mangledName;
    }

    
    std::vector<std::shared_ptr<FunctionInputExpression>> cloneParameters() const {
        std::vector<std::shared_ptr<FunctionInputExpression>> clonedParams;
        for (const auto& parameter : parameters) {
            // A class's `parameters` also hold its method expressions (ConstructClassPrototype pushes them
            // there). They are not inputs: casting them gave nullptr entries that crashed Call argument
            // binding (BUG-015). Keep only real inputs.
            if (!parameter) continue;
            auto input = std::dynamic_pointer_cast<FunctionInputExpression>(parameter->clone());
            if (input) clonedParams.push_back(input);
        }
        return clonedParams;
    }

    std::vector<std::shared_ptr<Expression>> getParameters() const {
        return parameters;
    }

    std::string toString() const override {
        std::string paramsStr;
        for (const auto& param : parameters) {
            if (!paramsStr.empty()) paramsStr += ", ";
            paramsStr += param->toString();
        }
        return "Callable: " + name + "(" + paramsStr + ")";
    }

    
    std::shared_ptr<Expression> clone() const override {
        std::vector<std::shared_ptr<Expression>> clonedParams;
        for (const auto& param : parameters) {
            clonedParams.push_back(param ? param->clone() : nullptr);
        }
        return std::make_shared<Callable>(name, mangledName, clonedParams, isVarArg);
    }
};

struct CallExpression : public Expression {
    std::string calleeName;
    std::string functionTypeName;
    std::string instanceName;
    std::vector<std::shared_ptr<Expression>> args;
    std::vector<std::shared_ptr<MemberExpression>> members;
    std::shared_ptr<Expression> calleeExpr;
    std::shared_ptr<FunctionType> calleeFnType;

    bool isGlobal;

    // Step 6d: a virtual method call through a class pointer/reference. `virtualClass` is the STATIC class the
    // receiver is typed as, `virtualSlot` the vtable slot of the method in that class (-1 = ordinary direct call).
    // Codegen loads the slot from the receiver's __vptr and calls indirectly.
    std::string virtualClass;
    int virtualSlot = -1;
    bool staticDispatch = false;   // `super.f()`: codegen must not turn this into a virtual call

    // Mangled name of the constructor overload the call was bound to (`Str.String.constructor(Str.String*,Char*)`).
    // With opaque pointers `Arena*`, `char*` and `T&` are all `ptr`, so codegen cannot tell constructor overloads
    // apart from the argument values; it uses this name instead. Empty when the call did not bind one.
    std::string ctorMangledName;

    CallExpression(const std::string& calleeName, const std::vector<std::shared_ptr<Expression>>& args = {}, std::shared_ptr<Type> returnType = nullptr)
    : calleeName(calleeName), args(args) {
        type = returnType;
    }

    CallExpression(const std::string& objectName,
        const std::string& instanceName,
        const std::vector<std::shared_ptr<Expression>>& args = {},
        std::shared_ptr<Type> returnType = nullptr,
        bool isGlobal = true
    )
    : calleeName(objectName), instanceName(instanceName), args(args), isGlobal(isGlobal) {
        type = returnType;
    }

    CallExpression(std::shared_ptr<Expression> calleeExpr,
               const std::vector<std::shared_ptr<Expression>>& args,
               std::shared_ptr<FunctionType> fnType)
        : calleeExpr(calleeExpr), calleeFnType(fnType) {
        this->args = args;
        this->type = fnType ? fnType->returnType : nullptr;
    }

    
    std::shared_ptr<Expression> clone() const override {
        std::vector<std::shared_ptr<Expression>> clonedArgs;
        for (const auto& arg : args) {
            clonedArgs.push_back(arg ? arg->clone() : nullptr);
        }
        auto copy = std::make_shared<CallExpression>(
            calleeName,
            instanceName,
            clonedArgs,
            type ? type->clone() : nullptr
        );
        copy->virtualClass = virtualClass;
        copy->virtualSlot = virtualSlot;
        copy->ctorMangledName = ctorMangledName;
        return copy;
    }
    std::string toString() const override {
        if (instanceName.empty()) {
            return "Call: " + calleeName;
        }
        return "Call create instance '" + instanceName + "' of object '" + calleeName + "'.";
    }
};
}