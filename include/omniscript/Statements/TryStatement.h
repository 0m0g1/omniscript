// omniscript/Statements/TryStatement.h
#pragma once
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Expressions/TryExpression.h>
#include <omniscript/Core/Core.h>

namespace Omniscript {

namespace TryDetail {
// Same helper as in ControlFlowStatements.cpp: a body receives the enclosing function's return type, so a
// `return` inside a try or catch block is typed like any other.
template <typename Body>
void inheritEnclosingType(Statement* self, const std::shared_ptr<Body>& body) {
    auto typedSelf = dynamic_cast<TypedStatement*>(self);
    auto typedBody = std::dynamic_pointer_cast<TypedStatement>(body);
    if (typedSelf && typedBody && typedSelf->getType()) {
        typedBody->setType(typedSelf->getType());
    }
}
} // namespace TryDetail

// One catch clause as parsed. For `catch (e: T)` the parser builds `decl` by parsing the text `let e: T;`
// (the same trick parseArena uses), so the type is resolved by the ordinary declaration code. The
// catch-all `catch { }` has an empty varName and no decl.
struct CatchClause {
    std::string varName;
    std::shared_ptr<Statement> decl;
    std::shared_ptr<BlockStatement> body;
    FileSpan span;
};

// try { ... } catch (e: T) { ... } catch { ... }
class TryStatement : public ControlFlowStatement {
public:
    std::shared_ptr<BlockStatement> body;
    std::vector<CatchClause> clauses;

    TryStatement(std::shared_ptr<BlockStatement> body, std::vector<CatchClause> clauses)
        : body(std::move(body)), clauses(std::move(clauses)) {}

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }

    std::shared_ptr<Expression> express(SymbolTableType scope) override {
        if (!body) {
            console.reportError(Console::SYNTAX_ERROR, "try needs a block", getSpan());
            return nullptr;
        }
        if (clauses.empty()) {
            console.reportError(Console::SYNTAX_ERROR, "try needs at least one catch clause", getSpan());
            return nullptr;
        }

        auto tryExpr = std::make_shared<TryExpression>();

        {
            auto localScope = scope->createChildScope("try");
            extendContextOf(body);
            body->isGlobal = false;
            TryDetail::inheritEnclosingType(this, body);
            tryExpr->body = body->express(localScope);
            if (!tryExpr->body) {
                console.reportError(Console::RUNTIME_ERROR, "Failed to evaluate the try block", body->getSpan());
                return nullptr;
            }
        }

        bool sawCatchAll = false;
        for (auto& clause : clauses) {
            if (sawCatchAll) {
                console.reportError(Console::SYNTAX_ERROR,
                                    "This catch clause can never run: it follows a catch-all 'catch { }'",
                                    clause.span);
                return nullptr;
            }

            // The variable lives in the clause's own scope, next to the block that uses it.
            auto localScope = scope->createChildScope("catch");
            CatchClauseExpression c;

            if (clause.decl) {
                extendContextOf(clause.decl);
                c.decl = clause.decl->express(localScope);
                if (!c.decl || !c.decl->type) {
                    console.reportError(Console::TYPE_ERROR,
                                        "Unknown type in catch (" + clause.varName + ": ...)", clause.span);
                    return nullptr;
                }
                c.varName = clause.varName;
                c.typeName = errorTypeName(c.decl->type);   // the throw side uses the same function
            } else {
                sawCatchAll = true;
                c.isCatchAll = true;
            }

            if (!clause.body) {
                console.reportError(Console::SYNTAX_ERROR, "catch needs a block", clause.span);
                return nullptr;
            }
            extendContextOf(clause.body);
            clause.body->isGlobal = false;
            TryDetail::inheritEnclosingType(this, clause.body);
            c.body = clause.body->express(localScope);
            if (!c.body) {
                console.reportError(Console::RUNTIME_ERROR, "Failed to evaluate the catch block", clause.span);
                return nullptr;
            }
            tryExpr->clauses.push_back(std::move(c));
        }

        tryExpr->setSpan(this->getSpan());
        return tryExpr;
    }

    std::string toString() const override {
        return "Try with " + std::to_string(clauses.size()) + " catch clause(s)";
    }
    std::string formatError(const std::string& msg) const override {
        return "Error in try statement.\n" + msg;
    }
    std::shared_ptr<Statement> clone() const override {
        std::vector<CatchClause> cloned;
        for (const auto& c : clauses) {
            CatchClause n;
            n.varName = c.varName;
            n.decl = c.decl ? c.decl->clone() : nullptr;
            n.body = c.body ? std::dynamic_pointer_cast<BlockStatement>(c.body->clone()) : nullptr;
            n.span = c.span;
            cloned.push_back(std::move(n));
        }
        auto copy = std::make_shared<TryStatement>(
            body ? std::dynamic_pointer_cast<BlockStatement>(body->clone()) : nullptr, std::move(cloned));
        copy->setSpan(getSpan());
        return copy;
    }
};

// throw <expr>;
// Shaped like ReturnStatement (a Terminator): code after it in the block is unreachable.
class ThrowStatement : public Terminator, public ContextAwareStatement {
public:
    std::shared_ptr<Statement> value;

    explicit ThrowStatement(std::shared_ptr<Statement> value) : value(std::move(value)) {}

    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    bool hasSideEffects() override { return true; }
    bool isCompileTimeEvaluatable() override { return false; }

    std::shared_ptr<Expression> express(SymbolTableType scope) override {
        if (!value) {
            console.reportError(Console::SYNTAX_ERROR, "throw needs a value: throw <expression>;", getSpan());
            return nullptr;
        }
        extendContextOf(value);
        auto valueExpr = value->express(scope);
        if (!valueExpr || !valueExpr->type) {
            console.reportError(Console::RUNTIME_ERROR, "Failed to evaluate the value of throw", value->getSpan());
            return nullptr;
        }
        auto throwExpr = std::make_shared<ThrowExpression>(valueExpr, errorTypeName(valueExpr->type));
        throwExpr->setSpan(this->getSpan());
        return throwExpr;
    }

    std::string toString() const override {
        return "Throw: " + (value ? value->toString() : std::string("null"));
    }
    std::string formatError(const std::string& msg) const override {
        return "Error in throw statement.\n" + msg;
    }
    std::shared_ptr<Statement> clone() const override {
        auto copy = std::make_shared<ThrowStatement>(value ? value->clone() : nullptr);
        copy->setSpan(getSpan());
        return copy;
    }
};

} // namespace Omniscript