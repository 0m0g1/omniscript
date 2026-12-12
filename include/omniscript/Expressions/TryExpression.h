// omniscript/Expressions/TryExpression.h
#pragma once
#include <omniscript/Expressions/Expression.h>

namespace Omniscript {

// The name a throw and a catch clause are matched on. Type::getName() gave the same string for different types, so
// this uses toString() (falling back to getName()); both sides must call this so the strings agree.
inline std::string errorTypeName(const std::shared_ptr<Type>& t) {
    if (!t) return std::string();
    std::string n = t->toString();   // getName() is not distinct per type (int and char* gave the same name)
    if (n.empty()) n = t->getName();
    if (n == "* String") n = "* Char";   // a string literal is typed `* String`; the guide's string type is `char*`
    if (n == "String") n = "* Char";     // the `string` type is also a pointer to text: `catch (e: string)` takes a thrown literal / char*
    return n;
}

// One `catch (e: T) { ... }` clause, or the catch-all `catch { ... }` (empty varName / typeName / decl).
struct CatchClauseExpression {
    std::string varName;                  // the bound variable; empty for the catch-all
    std::string typeName;                 // errorTypeName() of the caught type; empty for the catch-all
    bool isCatchAll = false;              // `catch { }`; decided here, not by an empty typeName
    std::shared_ptr<Expression> decl;     // `let e: T;`, emitted first; the IR generator then moves the payload into it
    std::shared_ptr<Expression> body;

    CatchClauseExpression clone() const {
        CatchClauseExpression c;
        c.varName = varName;
        c.typeName = typeName;
        c.isCatchAll = isCatchAll;
        c.decl = decl ? decl->clone() : nullptr;
        c.body = body ? body->clone() : nullptr;
        return c;
    }
};

// `try { body } catch (e: T) { ... } catch { ... }`
// No unwinder: a throw stores its payload in the module's error slot and leaves through the same exit path as
// `return` (destructors and defers run), then branches to the innermost try's dispatch block. See IRGenTry.cpp.
struct TryExpression : public Expression {
    std::shared_ptr<Expression> body;
    std::vector<CatchClauseExpression> clauses;

    TryExpression() { type = Type::createInvalid(); }   // statement-like, produces no value

    std::string toString() const override {
        return "Try(" + (body ? body->toString() : std::string("null")) + ", " +
               std::to_string(clauses.size()) + " catch)";
    }

    std::shared_ptr<Expression> clone() const override {
        auto copy = std::make_shared<TryExpression>();
        copy->body = body ? body->clone() : nullptr;
        for (const auto& c : clauses) copy->clauses.push_back(c.clone());
        copy->setSpan(getSpan());
        return copy;
    }
};

// `throw <expr>;`   `typeName` (Type::getName() of the value) is what a catch clause is matched against.
struct ThrowExpression : public Expression {
    std::shared_ptr<Expression> value;
    std::string typeName;

    ThrowExpression(std::shared_ptr<Expression> value, std::string typeName)
        : value(std::move(value)), typeName(std::move(typeName)) {
        type = Type::createInvalid();
    }

    std::string toString() const override {
        return "Throw(" + (value ? value->toString() : std::string("null")) + ")";
    }

    std::shared_ptr<Expression> clone() const override {
        auto copy = std::make_shared<ThrowExpression>(value ? value->clone() : nullptr, typeName);
        copy->setSpan(getSpan());
        return copy;
    }
};

} // namespace Omniscript