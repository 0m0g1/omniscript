// include\omniscript\SafeConstant.h
#pragma once
// Integer value of a constant expression (integer literals, unary minus, + - *), for the `safe` constant-UB
// checks (division by zero, shift counts, constant array indexes). Works on AST nodes, before express().

#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <cstdint>
#include <memory>

namespace Omniscript {

inline bool safeConstant(const std::shared_ptr<Statement>& s, int64_t& out, int depth = 0) {
    if (!s || depth > 16) return false;
    if (auto lit = std::dynamic_pointer_cast<IntegerLiteral>(s)) {
        out = static_cast<int64_t>(lit->value);
        return true;
    }
    if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(s)) {
        int64_t v = 0;
        if (un->getPosition() != ASTUnaryExpression::Position::Prefix ||
            un->getOperator().getType() != TokenTypes::Minus || !safeConstant(un->getOperand(), v, depth + 1)) return false;
        out = static_cast<int64_t>(0 - static_cast<uint64_t>(v));
        return true;
    }
    if (auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(s)) {
        int64_t a = 0, b = 0;
        if (!safeConstant(bin->getLeft(), a, depth + 1) || !safeConstant(bin->getRight(), b, depth + 1)) return false;
        const uint64_t ua = static_cast<uint64_t>(a), ub = static_cast<uint64_t>(b);
        switch (bin->getOperator().getType()) {
            case TokenTypes::Plus:     out = static_cast<int64_t>(ua + ub); return true;
            case TokenTypes::Minus:    out = static_cast<int64_t>(ua - ub); return true;
            case TokenTypes::Multiply: out = static_cast<int64_t>(ua * ub); return true;
            default: return false;
        }
    }
    return false;
}

} // namespace Omniscript