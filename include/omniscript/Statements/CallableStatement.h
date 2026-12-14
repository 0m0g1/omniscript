#pragma once
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>

#include <omniscript/Expressions/FunctionExpression.h>

namespace Omniscript {

class ParameterStatement : 
public NamedStatement, 
public TypedStatement,
public ContextAwareStatement {
public:
    bool isVariadic = false;
    bool isConstant = false;
    std::shared_ptr<Statement> defaultValue;

    ParameterStatement(
        std::string name,
        std::shared_ptr<Statement> defaultValue = nullptr,
        bool isConst = false
    ) : isConstant(isConst), defaultValue(defaultValue) {
            setName(name);
        }
    
    ParameterStatement(const ParameterStatement& other)
        : NamedStatement(other), TypedStatement(other),
          isVariadic(other.isVariadic), isConstant(other.isConstant),
          defaultValue(other.defaultValue ? other.defaultValue->clone() : nullptr) 
    {
        setSpan(other.getSpan());
    }

    std::string getName() const override { return name; }
    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::string toString() const override { 
        return "Parameter: " + (defaultValue? defaultValue->toString() : "no default value"); 
    }
    std::string formatError(const std::string& msg) const override {
        return "Error in parameter '" + name + "'.\n" + msg;
    };
    std::shared_ptr<Statement> getDefaultValue();

    std::shared_ptr<Statement> clone() const override {
        return std::make_shared<ParameterStatement>(*this);
    }
};

class ASTCallable: public NamedStatement {
public:
    std::vector<std::shared_ptr<Statement>> defaultParams;

    ASTCallable(std::vector<std::shared_ptr<Statement>> params = {}) : defaultParams(params) {}
    ~ASTCallable() = default;

    virtual std::string toString() const override { return "ASTCallableStatement"; }
    
    std::vector<std::shared_ptr<ParameterStatement>> cloneParameters() {
        std::vector<std::shared_ptr<ParameterStatement>> clonedParams;

        for (const auto& param : defaultParams) {
            clonedParams.push_back(std::dynamic_pointer_cast<ParameterStatement>(param->clone()));
        }

        return clonedParams;
    }
};

class Call : public TypedStatement, public NamedStatement, public ContextAwareStatement {
    friend class GenericInstantiator;
public:
    Call(const std::string& calleeName, std::vector<std::shared_ptr<Statement>>& arguments) :
        callee(calleeName), args(arguments) {
        setName(calleeName);
    }
    
    Call(const std::string& objectType, const std::string& instanceName, std::vector<std::shared_ptr<Statement>>& arguments) :
        callee(objectType), instanceName(instanceName), args(arguments) {
        setName(objectType);
    }
    
    Call(std::shared_ptr<Statement> expr, const std::string& calleeName, std::vector<std::shared_ptr<Statement>>& arguments) :
        expr(expr), callee(calleeName), args(arguments) {
        setName(calleeName);
    }
    
    Call(std::shared_ptr<Statement> expr, const std::string& objectType, const std::string& instanceName, std::vector<std::shared_ptr<Statement>>& arguments) :
        expr(expr), callee(objectType), instanceName(instanceName), args(arguments) {
        setName(objectType);
    }

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::string toString() const override { return "Call: " + callee; }
    std::string getName() const override { return callee; }
    
    static bool matchArgumentsToParameters(
        const std::vector<std::shared_ptr<FunctionInputExpression>>& args,
        const std::vector<std::shared_ptr<FunctionInputExpression>>& params,
        SymbolTableType scope
    );
    
    void setInstanceName(const std::string& name) { instanceName = name; }
    
    std::string formatError(const std::string& msg) const override {
        return "Error calling '" + callee + (instanceName.empty() ? "'" : "' for instance '" + instanceName + "'") + ".\n" + msg;
    }
    
    void markAsConstant() {
        isFromConstantAssignment = true;
    }
    
    static std::string resolveFunctionOverload(
        const std::string& calleeName,
        const std::vector<std::shared_ptr<Statement>>& args,
        const SymbolTableType& scope
    );

    std::shared_ptr<Statement> clone() const override {
        std::vector<std::shared_ptr<Statement>> copiedArgs;
        for (const auto& arg : args) {
            copiedArgs.push_back(arg ? arg->clone() : nullptr);
        }

        std::shared_ptr<Statement> copiedExpr = expr ? expr->clone() : nullptr;
        std::shared_ptr<Call> clonedCall;

        if (copiedExpr && !instanceName.empty()) {
            clonedCall = std::make_shared<Call>(copiedExpr, callee, instanceName, copiedArgs);
        } else if (copiedExpr) {
            clonedCall = std::make_shared<Call>(copiedExpr, callee, copiedArgs);
        } else if (!instanceName.empty()) {
            clonedCall = std::make_shared<Call>(callee, instanceName, copiedArgs);
        } else {
            clonedCall = std::make_shared<Call>(callee, copiedArgs);
        }

        clonedCall->isFromAssignment = isFromAssignment;
        if (isFromConstantAssignment) {
            clonedCall->markAsConstant();
        }

        clonedCall->setSpan(getSpan());
        return clonedCall;
    }

    bool isFromAssignment = false;
    bool staticDispatch = false;   // call the named method itself, never through the vtable (`super.f()`)

private:
    bool isFromConstantAssignment = false;
    std::string callee;
    std::string instanceName;
    std::vector<std::shared_ptr<Statement>> args;
    std::shared_ptr<Statement> expr;

    // Helper methods for express()
    std::string resolveImpliedTargetName(const std::string& targetName);
    std::string buildContextualName(const std::string& targetName, const std::string& impliedTargetName, SymbolTableType scope);
    void addThisArgument(const std::string& targetName, std::shared_ptr<UserDefinedType> udt);
    void logArgumentDetails();
    
    std::shared_ptr<Expression> findCallable(const std::string& contextualName, SymbolTableType scope);
    std::vector<std::shared_ptr<Expression>> findOverloadsInContext(SymbolTableType scope);
    std::shared_ptr<Expression> resolveOverload(
        const std::vector<std::shared_ptr<Expression>>& overloads, 
        SymbolTableType scope
    );
    
    void coerceArgumentTypes(const std::vector<std::shared_ptr<FunctionInputExpression>>& inputParams);
    std::vector<std::shared_ptr<FunctionInputExpression>> evaluateArguments(SymbolTableType scope);
    std::string getEvaluatedCalleeName(std::shared_ptr<Expression> called, const std::string& contextualName);
    
    bool processArguments(
        const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
        SymbolTableType localScope,
        SymbolTableType scope,
        std::vector<std::shared_ptr<Expression>>& collectedArgs
    );
    
    bool processNamedArguments(
        const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
        SymbolTableType localScope,
        SymbolTableType scope,
        std::unordered_set<std::string>& providedParams,
        size_t& namedArgsCount,
        std::vector<std::shared_ptr<Expression>>& collectedArgs
    );
    
    bool processPositionalArguments(
        const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
        SymbolTableType localScope,
        SymbolTableType scope,
        const std::unordered_set<std::string>& providedParams,
        size_t& positionalArgIndex,
        size_t namedArgsCount,
        std::vector<std::shared_ptr<Expression>>& collectedArgs
    );
    
    bool handleVariadicParameter(
        const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
        SymbolTableType localScope,
        SymbolTableType scope,
        int& i,
        size_t& positionalArgIndex,
        std::shared_ptr<FunctionExpression> calledFunc,
        std::vector<std::shared_ptr<Expression>>& collectedArgs
    );
    
    bool processRegularPositionalArgument(
        std::shared_ptr<Statement> arg,
        std::shared_ptr<FunctionInputExpression> param,
        SymbolTableType localScope,
        SymbolTableType scope,
        size_t& positionalArgIndex,
        int paramIndex,
        std::vector<std::shared_ptr<Expression>>& collectedArgs
    );
    
    std::shared_ptr<Expression> createCallExpression(
        const std::string& evaluatedCallee,
        const std::vector<std::shared_ptr<FunctionInputExpression>>& parameters,
        SymbolTableType localScope,
        std::shared_ptr<Expression> called,
        const std::vector<std::shared_ptr<Expression>>& collectedArgs
    );

    std::shared_ptr<Expression> handleMemberAccessCall(
        std::shared_ptr<Statement> memberAccess,   // the receiver: a member access, or `this` for a bare method call
        SymbolTableType scope
    );

    std::shared_ptr<Expression> resolveMethodOverload(
        const std::vector<std::shared_ptr<Expression>>& overloads,
        std::shared_ptr<Expression> baseExpr,
        SymbolTableType scope
    );
};

class ObjectConstructorStatement :
public TypedStatement,
public NamedStatement,
public ContextAwareStatement {
    friend class GenericInstantiator;
private:
    std::shared_ptr<Statement> expr;
    std::string objectType;
    std::string instanceName;
    std::vector<std::shared_ptr<Statement>> constructorArgs;

public:
    ObjectConstructorStatement(
        const std::string& objectType,
        const std::string& instanceName,
        std::vector<std::shared_ptr<Statement>> args = {})
        : objectType(objectType),
            instanceName(instanceName),
            constructorArgs(args) {}
    
    ObjectConstructorStatement(
        std::shared_ptr<Statement> expr,
        const std::string& objectType,
        const std::string& instanceName,
        std::vector<std::shared_ptr<Statement>> args = {})
        :   expr(expr),
            objectType(objectType),
            instanceName(instanceName),
            constructorArgs(args) {
                this->name = instanceName;
            }

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::string toString() const override { 
        return "ObjectConstructor(" + objectType + " " + instanceName + ")"; 
    }
    std::string formatError(const std::string& msg) const override {
        return "Error constructing object '" + instanceName + "'.\n" + msg;
    };
    void setInstanceName(const std::string& name) {
        this->name = name;
        instanceName = name; 
    }
    std::shared_ptr<Statement> clone() const override {
    // Clone the constructor arguments
    std::vector<std::shared_ptr<Statement>> clonedArgs;
        clonedArgs.reserve(constructorArgs.size());
        for (const auto& arg : constructorArgs) {
            clonedArgs.push_back(arg ? arg->clone() : nullptr);
        }

        // Clone the expression if it exists
        std::shared_ptr<ObjectConstructorStatement> copy;
        if (expr) {
            copy = std::make_shared<ObjectConstructorStatement>(
                expr->clone(),
                objectType,
                instanceName,
                clonedArgs
            );
        } else {
            copy = std::make_shared<ObjectConstructorStatement>(
                objectType,
                instanceName,
                clonedArgs
            );
        }
        copy->name = name;
        copy->setSpan(getSpan());
        return copy;
    }
};

class ArgumentStatement :
public NamedStatement, 
public TypedStatement,
public ContextAwareStatement {
public:
    std::string name;
    std::shared_ptr<Statement> value;
    bool isConstant;

    ArgumentStatement(std::string name, std::shared_ptr<Statement> value = nullptr, bool isConstant = false)
        : name(name), value(value), isConstant(isConstant) {}

    std::string getName() const override { return name; }
    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::string toString() const override { 
        return "Argument: " + (value? value->toString() : " no value"); 
    }
    std::string formatError(const std::string& msg) const override {
        return "Error in '" + toString() + "'.\n" + msg;
    };
    std::shared_ptr<Statement> clone() const override {
        auto copy = std::make_shared<ArgumentStatement>(name, value ? value->clone() : nullptr, isConstant);
        copy->setType(getType());
        copy->setSpan(getSpan());
        return copy;
    }
};

} //namespace Omniscript