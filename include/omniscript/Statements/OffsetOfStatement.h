#pragma once
// Place next to SizeOfStatement.h (include/omniscript/Statements/OffsetOfStatement.h).
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Core/Core.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Expressions/LiteralExpressions.h>

namespace Omniscript {

// `offsetof(T, field)`: like sizeof, the struct type is kept in its own field and measured at codegen.
class OffsetOfStatement : public TypedStatement, public NamedStatement {
public:
    std::shared_ptr<Type> measuredType;
    std::string fieldName;

    std::shared_ptr<Statement> evaluate(SymbolTableType) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType) override {
        auto e = std::make_shared<OffsetOfExpression>(measuredType, fieldName);
        e->setSpan(getSpan());
        return e;
    }
    std::string toString() const override {
        return "OffsetOf(" + (measuredType ? measuredType->toString() : std::string("?")) + ", " + fieldName + ")";
    }
    std::string formatError(const std::string& msg) const override { return "Error in '" + toString() + "'.\n" + msg; }
    std::shared_ptr<Statement> clone() const override {
        auto c = std::make_shared<OffsetOfStatement>();
        c->measuredType = measuredType;
        c->fieldName = fieldName;
        c->setType(getType());
        c->setRootType(getRootType());
        c->setSpan(getSpan());
        return c;
    }
};

// `static_assert(condition, "message");`: a compile error when the condition is false (or not constant).
class StaticAssertStatement : public TypedStatement, public NamedStatement {
public:
    std::shared_ptr<Statement> condition;
    std::string message;

    std::shared_ptr<Statement> evaluate(SymbolTableType) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override {
        if (!condition) return nullptr;
        auto cond = condition->express(scope);
        if (!cond) return nullptr;
        auto e = std::make_shared<StaticAssertExpression>(cond, message);
        e->setSpan(getSpan());
        return e;
    }
    std::string toString() const override {
        return "StaticAssert(" + (condition ? condition->toString() : std::string("?")) + ")";
    }
    std::string formatError(const std::string& msg) const override { return "Error in '" + toString() + "'.\n" + msg; }
    std::shared_ptr<Statement> clone() const override {
        auto c = std::make_shared<StaticAssertStatement>();
        c->condition = condition ? condition->clone() : nullptr;
        c->message = message;
        c->setType(getType());
        c->setRootType(getRootType());
        c->setSpan(getSpan());
        return c;
    }
};

// Inline assembly statement / expression (see AsmExpression). Written in either surface form:
//   asm("cli");
//   asm("out dx, al" : : "{al}"(val), "{dx}"(port));
//   let v: u8 = asm("in al, dx" : "={al}"(u8) : "{dx}"(port));
//   asm { code: "out dx, al"; in al: val; in dx: port; clobber memory; }
class AsmStatement : public TypedStatement, public NamedStatement {
public:
    struct Input {
        std::string constraint;
        std::shared_ptr<Statement> value;
    };

    std::string text;
    bool attDialect = false;
    std::vector<AsmOutputOperand> outputs;
    std::vector<Input> inputs;
    std::vector<std::string> clobbers;

    std::shared_ptr<Statement> evaluate(SymbolTableType) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override {
        auto e = std::make_shared<AsmExpression>(text);
        e->attDialect = attDialect;
        e->outputs = outputs;
        e->clobbers = clobbers;
        for (const auto& in : inputs) {
            auto v = in.value ? in.value->express(scope) : nullptr;
            if (!v) return nullptr;   // the operand already reported its own error
            e->inputs.push_back({in.constraint, v});
        }
        e->setOutputType();
        e->setSpan(getSpan());
        return e;
    }
    std::string toString() const override { return "Asm(\"" + text + "\")"; }
    std::string formatError(const std::string& msg) const override { return "Error in '" + toString() + "'.\n" + msg; }
    std::shared_ptr<Statement> clone() const override {
        auto c = std::make_shared<AsmStatement>();
        c->text = text;
        c->attDialect = attDialect;
        c->outputs = outputs;
        for (const auto& in : inputs) c->inputs.push_back({in.constraint, in.value ? in.value->clone() : nullptr});
        c->clobbers = clobbers;
        c->setType(getType());
        c->setRootType(getRootType());
        c->setSpan(getSpan());
        return c;
    }
};

} // namespace Omniscript