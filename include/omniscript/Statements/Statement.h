#pragma once

#include <vector>
#include <memory>
#include <string>
#include <unordered_map>
#include <algorithm>
#include <sstream>
#include <typeinfo>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Types/BaseType.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Expressions/Expression.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Semantic/MemberModifiers.h>

namespace Omniscript {

class GenericInstantiator; // body-substitution visitor needs access to private AST members

using SymbolTableType = std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>>;

class Statement {
public:
    virtual ~Statement() = default;

    virtual std::shared_ptr<Statement> clone() const { return nullptr; }

    virtual std::shared_ptr<Statement> evaluate(SymbolTableType scope) { return nullptr; }
    virtual std::shared_ptr<Expression> express(SymbolTableType scope) { return nullptr; }
    virtual std::string toString() const { return "Statement"; }

    // ===== FileSpan Setters =====

    // From Token (for start position only)
    inline void setPosition(const Token& startToken, const Token& endToken) {
        span.start.line = startToken.getLine();
        span.start.col = startToken.getColumn();
        span.start.filePath = startToken.getFilePath();
        span.end.line = endToken.getLine();
        span.end.col = endToken.getColumn();
        span.end.filePath = endToken.getFilePath();
    }

    inline void setStartPosition(const Token& startToken) {
        span.start.line = startToken.getLine();
        span.start.col = startToken.getColumn();
        span.start.filePath = startToken.getFilePath();
    }

    inline void setEndPosition(const Token& endToken) {
        span.end.line = endToken.getLine();
        span.end.col = endToken.getColumn();
        span.end.filePath = endToken.getFilePath();
    }

    // From filePosition structs
    inline void setStartPosition(const filePosition& start) {
        span.start = start;
    }

    inline void setEndPosition(const filePosition& end) {
        span.end = end;
    }

    // From both positions
    inline void setPosition(const filePosition& start, const filePosition& end) {
        span.start = start;
        span.end = end;
    }

    // From full FileSpan
    inline void setSpan(const FileSpan& newSpan) {
        span = newSpan;
    }

    // ===== FileSpan Getters =====
    inline const FileSpan& getSpan() const {
        return span;
    }

    inline filePosition getStartPosition() const {
        return span.start;
    }

    inline filePosition getEndPosition() const {
        return span.end;
    }

    // ===== Semantics =====
    virtual bool hasSideEffects() { return true; }

    virtual bool isCompileTimeEvaluatable() {
        return !hasSideEffects();
    }

    virtual std::string formatError(const std::string& msg) const {
        return msg;
    }

    protected:
        FileSpan span;
};

class Initializer : public Statement {
public:
    std::vector<std::shared_ptr<Statement>> body = {};
    Initializer() {
        initialize();
    }

    void initialize();
    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
};

class NamedStatement: public virtual Statement {
public:
    ~NamedStatement() = default;
    virtual std::string getName() const { return name; };
    virtual void setName(const std::string& newName) { name = newName; }
    virtual std::string toString() const override { return name; }

protected:
    std::string name;
};

class TypedStatement : public virtual Statement {
public:
    explicit TypedStatement() :type(nullptr) {}
    explicit TypedStatement(const std::string& typeName) : typeName(typeName) {}
    virtual ~TypedStatement() = default;

    std::string typeName;
    std::shared_ptr<Type> getType() const { return type; }
    std::shared_ptr<Type> getRootType() const { return rootType; }
    void setRootType(std::shared_ptr<Type> newType) { if (!rootType) { rootType = newType; } }
    // Unconditional overwrite (setRootType only fills an empty slot). Used by generic monomorphization.
    void replaceRootType(std::shared_ptr<Type> newType) { rootType = newType; }
    void setTypeName(const std::string& newTypeName) { typeName = newTypeName; }
    void setType(std::shared_ptr<Type> newType) { type = newType; }
    virtual std::string toString() const override { return "TypedStatement"; }

protected:
    std::shared_ptr<Type> type;
    std::shared_ptr<Type> rootType;
};
    
class ScopedStatement: public virtual TypedStatement {
public:
    ~ScopedStatement() = default;
    virtual std::string toString() const override { return "ScopedStatement"; }
};

class Terminator: public virtual TypedStatement {
public:
    ~Terminator() = default;
    virtual std::string toString() const override { return "TerminatorStatement"; }
};

class ContextAwareStatement : public virtual Statement {
protected:
    std::vector<std::string> accessContext;
    
public:
    void setAccessContext(const std::vector<std::string>& context) {
        accessContext = context;
    }
    
    const std::vector<std::string>& getAccessContext() const {
        return accessContext;
    }
    
    void pushContext(const std::string& newContext) {
        accessContext.push_back(newContext);
    }
    
    void popContext() {
        if (!accessContext.empty()) {
            accessContext.pop_back();
        }
    }

    std::vector<std::string> copyContext() const {
        return std::vector<std::string>(accessContext);
    }

    std::vector<std::string> createChildContext() const {
        return copyContext();
    }

    void extendContextOf(std::shared_ptr<Statement> statement) const {
        auto ctxStmt = std::dynamic_pointer_cast<ContextAwareStatement>(statement);
        
        if (!ctxStmt) {
            return;
        }

        auto newContext = this->copyContext();   
        const auto& existingContext = ctxStmt->getAccessContext();
        newContext.insert(newContext.end(), existingContext.begin(), existingContext.end());
        
        ctxStmt->setAccessContext(newContext);
    }

    bool containsContext(const std::string& contextName) const {
        return std::find(accessContext.begin(), accessContext.end(), contextName) 
               != accessContext.end();
    }

    template<typename Comparator>
    bool containsContext(const std::string& contextName, Comparator comp) const {
        return std::find_if(accessContext.begin(), accessContext.end(),
            [&](const std::string& ctx){ return comp(ctx, contextName); }) 
            != accessContext.end();
    }

    template<typename Predicate>
    bool containsContext(Predicate pred) const {
        return std::any_of(accessContext.begin(), accessContext.end(), pred);
    }

    std::string getContextAsString(const std::string& header = "Access Context") const {
        std::ostringstream oss;
        oss << "=== " << header << " ===\n";
        
        if (accessContext.empty()) {
            oss << "  <empty>\n";
        } else {
            for (size_t i = 0; i < accessContext.size(); ++i) {
                oss << "  " << i << ": " << accessContext[i] << "\n";
            }
        }
        
        oss << "===================\n";
        return oss.str();
    }

    void validateAccessiblity(std::string baseTypeName, std::string memberName, SymbolTableType scope);
};

class ASTExpression : 
public virtual Statement,
public virtual ContextAwareStatement {
public:
    virtual ~ASTExpression() = default;
    virtual bool isTruthy(SymbolTableType scope) const {
        return false;
    }
    std::string toString() const override {
        return "ASTExpression";
    }
};

class Literal : public TypedStatement, public ASTExpression {
public:
    virtual ~Literal() = default;

    virtual std::string toString() const override { return "LiteralStatement"; }

    virtual bool hasSideEffects() override { return false; }

    virtual bool isCompileTimeEvaluatable() override { return true; }
    virtual std::shared_ptr<Literal> castTo(std::shared_ptr<Type> targetType) const { return nullptr; }
};

class GenericHolder {
public:
    std::vector<std::shared_ptr<Statement>> body;
    std::vector<std::string> typeParams;

    std::unordered_map<std::string, std::shared_ptr<Type>> genericTypeMap;

    GenericHolder(const std::vector<std::shared_ptr<Statement>>& body = {}) : body(body) {}

    inline void addGenericParam(const std::string& name) {
        typeParams.push_back(name);
    }

    inline void bindGeneric(const std::string& name, const std::shared_ptr<Type>& type) {
        genericTypeMap[name] = type;
    }

    inline std::shared_ptr<Type> resolveGeneric(const std::string& name) const {
        auto it = genericTypeMap.find(name);
        return it != genericTypeMap.end() ? it->second : nullptr;
    }

    inline void inheritGenericsFrom(const GenericHolder& other) {
        for (const auto& name : other.typeParams) {
            this->addGenericParam(name);
        }
        for (const auto& [name, type] : other.genericTypeMap) {
            this->bindGeneric(name, type);
        }
    }

    inline void resolveGenerics() {
        for (const auto& stmt : body) {
            if (auto typed = std::dynamic_pointer_cast<TypedStatement>(stmt)) {
                auto t = typed->getType();
                if (t && t->isGeneric()) {
                    auto resolved = resolveGeneric(t->getName());
                    if (resolved) {
                        typed->setType(resolved);
                    }
                }
            }

            if (auto innerHolder = std::dynamic_pointer_cast<GenericHolder>(stmt)) {
                innerHolder->inheritGenericsFrom(*this);
                innerHolder->resolveGenerics();
            }
        }
    }
    
    inline std::vector<std::shared_ptr<TypeExpression>> createTypeExpressionListFromBoundGenerics() {
        std::vector<std::shared_ptr<TypeExpression>> result;
        result.reserve(genericTypeMap.size());
    
        for (const auto& [name, typePtr] : genericTypeMap) {
            DEBUG_LOG("Creating generic '" + name + "' of kind '" + typePtr->toString() + "'.");
            result.emplace_back(std::make_shared<TypeExpression>(name, typePtr));
        }
    
        return result;
    }
    
    virtual ~GenericHolder() = default;
};

class BlockStatement : 
public ScopedStatement, 
public GenericHolder,
public ContextAwareStatement {
public:
    bool isGlobal = true;
    std::vector<std::shared_ptr<Statement>> statements;
    
    BlockStatement(std::vector<std::shared_ptr<Statement>> statements = {})
        : GenericHolder(statements), statements(statements) {}

    static std::shared_ptr<BlockStatement> create() {
        return std::make_shared<BlockStatement>();
    }

    static std::shared_ptr<BlockStatement> create(std::vector<std::shared_ptr<Statement>> statements) {
        return std::make_shared<BlockStatement>(statements);
    }

    void addStatement(std::shared_ptr<Statement> stmt) {
        statements.push_back(stmt);
    }

    std::shared_ptr<Statement> clone() const override {
        DEBUG_LOG("Cloning a block statement");
        std::vector<std::shared_ptr<Statement>> clonedStatements;
        for (const auto& stmt : statements) {
            clonedStatements.push_back(stmt->clone());  // Assuming Statement has a `clone` method
        }
        return std::make_shared<BlockStatement>(clonedStatements);
    }

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::vector<std::shared_ptr<Expression>> expressAsVector(SymbolTableType scope);
    
    std::string toString() const override {
        std::string result = "Block {\n";
        for (const auto& stmt : statements) {
            if (!stmt) {
                result += "    <null statement>\n";   // visible, not silent
                continue;
            }
            result += "    " + stmt->toString() + "\n";
        }
        result += "}";
        return result;
    }
    std::string formatError(const std::string& msg) const override {
        return "Error in code block.\n" + msg;
    };

    bool hasSideEffects() override;
    bool isCompileTimeEvaluatable() override;
    void recursiveInternalUpdate();
    void updateInternalContext();
};

template<typename T>
class MonomorphizedStatement : public virtual Statement {
public:
    std::unordered_map<std::string, std::shared_ptr<T>> specializations;

    void addSpecialization(const std::string& signature, std::shared_ptr<T> stmt) {
        specializations[signature] = stmt;
    }

    std::shared_ptr<T> getSpecialization(const std::string& signature) const {
        auto it = specializations.find(signature);
        return it != specializations.end() ? it->second : nullptr;
    }

    std::string toString() const override {
        std::string str = "MonomorphizedStatement<" + std::string(typeid(T).name()) + ">: {\n";
        for (const auto& [sig, val] : specializations) {
            str += "  " + sig + " => " + val->toString() + "\n";
        }
        return str + "}";
    }
};

class ASTCast : public TypedStatement, public ASTExpression {
    friend class GenericInstantiator;
    std::shared_ptr<Statement> value;
    std::shared_ptr<Type> targetType;
public:
    ASTCast(std::shared_ptr<Statement> value, std::shared_ptr<Type> targetType)
        : value(value), targetType(targetType) {
        setType(targetType);
    }

    std::shared_ptr<Statement> getValue() const { return value; }

    std::shared_ptr<Expression> express(SymbolTableType scope) override;

    std::string toString() const override {
        return "((" + targetType->toString() + ") " + value->toString() + ")";
    }

    std::shared_ptr<Statement> clone() const override {
        auto copy = std::make_shared<ASTCast>(value ? value->clone() : nullptr, targetType);
        copy->setSpan(getSpan());
        return copy;
    }
};

class Member : 
public NamedStatement,
public ContextAwareStatement {
public:
    Member(const std::string& memberName, std::shared_ptr<Statement> value, const MemberModifiers& modifiers)
        : value(value), modifiers(modifiers) {
        setName(memberName);
    }

    std::string getName() const override { return name; }
    std::shared_ptr<Statement> getValue() const { return value; }
    const MemberModifiers& getModifiers() const { return modifiers; }

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override {
        return nullptr; // Base members do not evaluate by default
    }

    // Keep express() abstract to enforce implementation in subclasses
    virtual std::shared_ptr<Expression> express(SymbolTableType scope) override = 0;

protected:
    std::shared_ptr<Statement> value;
    MemberModifiers modifiers;
};    

// class ObjectDestructorStatement : public Statement {
// private:
//     std::string variableName; // The variable holding the object reference

// public:
//     explicit ObjectDestructorStatement(const std::string& variableName)
//         : variableName(variableName) {}
//     std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    // std::shared_ptr<Expression> express(SymbolTableType scope) override;
//     std::string toString() const override { return "LiteralStatement"; }
// };


} // namespace Omniscript