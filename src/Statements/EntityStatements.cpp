#include <unordered_set>
#include <omniscript/Statements/EntityStatements.h>
#include <omniscript/Statements/LiteralStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>

#include <omniscript/Expressions/EntityExpressions.h>

namespace Omniscript {

// Constants exposed by a plain `enum` as bare names. GetVariable::express inlines these instead of
// emitting an access to an IR variable of that name (there is none: an enumerator is a plain integer).
static std::unordered_set<const Expression*>& enumMemberConstants() {
    static std::unordered_set<const Expression*> set;
    return set;
}
bool isEnumMemberConstant(const Expression* expr) {
    return expr && enumMemberConstants().count(expr) > 0;
}

std::shared_ptr<Expression> EnumValue::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    auto integer = std::make_shared<IntegerLiteral>(valueIndex)->express(scope);
    integer->setSpan(this->getSpan());
    return integer;
}

std::shared_ptr<Expression> EnumConstructor::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    auto expr = std::make_shared<EnumExpression>(name, hasLookup, isEnumClass);
    
    for (const auto& val : values) {
        auto valueExpr = val->express(scope);
        expr->addEntry(val->getIndex(), val->getName(), valueExpr);

        // Plain `enum` (not `enum class`) is C-style unscoped: `Run` works as well as `Mode.Run`.
        // A name that already resolves (another enum's member, a variable, a function) is left alone,
        // so an earlier declaration is never silently replaced; qualify the member instead.
        if (!isEnumClass && valueExpr) {
            if (scope->get(val->getName())) {
                DEBUG_LOG("[Enum] Member '" + val->getName() + "' of '" + name +
                          "' not exposed unqualified: the name is already in scope.");
            } else {
                scope->setConstant(val->getName(), valueExpr);
                enumMemberConstants().insert(valueExpr.get());
            }
        }
    }

    // Same integer type the enumerators were expressed with (int32).
    expr->underlyingType = std::make_shared<IntegerLiteral>(0)->express(scope)->getType();
    expr->type = expr->underlyingType;

    // Register like a struct does, so `Color` resolves as a symbol and `let c: Color` as a type.
    scope->addType(name, expr->underlyingType);
    scope->set(name, expr);

    expr->setSpan(this->getSpan());
    return expr;
}

} // namespace Omniscript