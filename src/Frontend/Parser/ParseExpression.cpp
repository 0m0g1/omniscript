// ParseExpression.cpp
#include <cstdio>
#include <variant>
#include <functional>
#include <algorithm>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/NewStatement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/ObjectLiteralStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>

#include <quadmath.h>

namespace Omniscript {

extern bool g_deferAssignmentToUnary;  // defined in ParseIdentifiers.cpp

// Builds a binary node and stamps it with the operator token's location. Without this the node had no
// span, so every type error reported by ASTBinaryExpression::express printed without a file/line.
static std::shared_ptr<Statement> makeBinary(const std::shared_ptr<Statement>& l, const Token& opTok,
                                             const std::shared_ptr<Statement>& r) {
    // A missing operand means the parser already reported a syntax error; propagate it instead of building a
    // node whose operands are null (every later pass dereferences them).
    if (!l || !r) return nullptr;
    auto node = std::make_shared<ASTBinaryExpression>(l, opTok, r);
    node->setSpan(FileSpan(opTok.getLine(), opTok.getColumn(),
                           opTok.getLine(), opTok.getColumn() + std::max<size_t>(1, opTok.getValue().size()) - 1,
                           opTok.getFilePath()));
    return node;
}

std::shared_ptr<Statement> Parser::parseExpression() {
    return parseTernaryExpression();
}

// True at `match ( ... ) {` (a newline may sit before the brace). A call to a function that is merely named
// `match` (`match(3)`, `if (match(x)) {`) is not followed by '{' right after its own ')', so it stays a call.
bool Parser::isMatchExpressionAhead() {
    if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "match") return false;
    if (lexer.peekToken(1).getType() != TokenTypes::LeftParen) return false;
    int depth = 0;
    int i = 1;
    for (;; i++) {
        const TokenTypes t = lexer.peekToken(i).getType();
        if (t == TokenTypes::EOI) return false;
        if (t == TokenTypes::LeftParen) depth++;
        else if (t == TokenTypes::RightParen && --depth == 0) break;
    }
    i++;
    while (lexer.peekToken(i).getType() == TokenTypes::Newline) i++;
    return lexer.peekToken(i).getType() == TokenTypes::LeftBrace;
}

// Value-producing match, lowered to a chain of ternaries: `c1 ? v1 : c2 ? v2 : default`. Patterns are the same as
// the statement form (`p`, `p, q`, `a...b`, `a..<b`, `_`). A ternary cannot declare a temporary, so the value being
// matched is re-read by every condition: it must be a variable or a field access (no calls, no side effects).
// The `_` arm is required (a value has to exist for every input).
std::shared_ptr<Statement> Parser::parseMatchExpression() {
    const Token startToken = currentToken;
    const FileSpan span(startToken.getLine(), startToken.getColumn(), startToken.getLine(),
                        startToken.getColumn() + 5, startToken.getFilePath());

    eat(TokenTypes::Identifier);   // 'match'
    eat(TokenTypes::LeftParen, "Expected '(' after 'match'.");
    const Token discTok = currentToken;   // first token of the matched value, for the error caret
    auto disc = parseExpression();
    if (!disc) {
        console.reportError(Console::SYNTAX_ERROR, "Failed to parse match expression",
            "To resolve this:\n1. Provide the value to match on", span);
        return nullptr;
    }
    eat(TokenTypes::RightParen, "Expected ')' after the match value.");
    while (currentToken.getType() == TokenTypes::Newline) eat(TokenTypes::Newline);
    eat(TokenTypes::LeftBrace, "Expected '{' to open the match body.");

    // After an error inside the body: skip to the closing '}' (we are inside the body, depth 1) so the leftover tokens
    // do not cascade into more parse errors, and hand back the value as a placeholder. Any parse error stops
    // compilation, so the placeholder is never generated.
    auto recoverFromBadMatch = [&]() -> std::shared_ptr<Statement> {
        int depth = 1;
        while (depth > 0 && currentToken.getType() != TokenTypes::EOI) {
            if (currentToken.getType() == TokenTypes::LeftBrace) depth++;
            else if (currentToken.getType() == TokenTypes::RightBrace) depth--;
            eat(currentToken.getType());
        }
        return disc;
    };
    const FileSpan discSpan(discTok.getLine(), discTok.getColumn(), discTok.getLine(),
                            discTok.getColumn() + static_cast<int>(std::max<size_t>(1, discTok.getValue().size())),
                            discTok.getFilePath());

    if (!std::dynamic_pointer_cast<GetVariable>(disc) && !std::dynamic_pointer_cast<MemberAccess>(disc)) {
        console.reportError(Console::SYNTAX_ERROR,
            "The value of a match expression must be a variable or a field",
            "To resolve this:\n1. Store the value first: let v = f(x); then match (v) { ... }\n"
            "2. A match expression re-reads its value in every arm test, so a call would run more than once", discSpan);
        return recoverFromBadMatch();
    }

    auto skipBlank = [&]() {
        while (currentToken.getType() == TokenTypes::Newline ||
               currentToken.getType() == TokenTypes::Semicolon ||
               currentToken.getType() == TokenTypes::Comma)
            eat(currentToken.getType());
    };
    auto isWildcard = [&]() {
        if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "_") return false;
        const TokenTypes next = lexer.peekToken(1).getType();
        return next == TokenTypes::Arrow || next == TokenTypes::Comma;
    };

    std::vector<std::pair<std::shared_ptr<Statement>, std::shared_ptr<Statement>>> arms;   // condition, value
    std::shared_ptr<Statement> defaultValue;

    skipBlank();
    while (currentToken.getType() != TokenTypes::RightBrace && currentToken.getType() != TokenTypes::EOI) {
        if (defaultValue) {
            console.reportError(Console::SYNTAX_ERROR,
                "This match arm can never run: it follows the default arm '_'",
                "To resolve this:\n1. Put '_ => ...' last", errorSpanAtCurrentToken());
            return recoverFromBadMatch();
        }

        std::shared_ptr<Statement> cond;
        bool isDefault = false;
        for (;;) {
            std::shared_ptr<Statement> one;
            if (isWildcard()) {
                eat(TokenTypes::Identifier);
                isDefault = true;
            } else {
                inMatchPattern_ = true;
                auto lo = parseExpression();
                inMatchPattern_ = false;
                if (!lo) {
                    console.reportError(Console::SYNTAX_ERROR, "Failed to parse a match pattern",
                        "To resolve this:\n1. Write: 1 => ..., 2, 3 => ..., 4...9 => ..., _ => ...",
                        errorSpanAtCurrentToken());
                    return recoverFromBadMatch();
                }
                if (currentToken.getType() == TokenTypes::Ellipsis) {
                    const bool exclusive = (currentToken.getValue() == "..<");
                    eat(TokenTypes::Ellipsis);
                    inMatchPattern_ = true;
                    auto hi = parseExpression();
                    inMatchPattern_ = false;
                    if (!hi) {
                        console.reportError(Console::SYNTAX_ERROR, "Failed to parse the end of a match range pattern",
                            "To resolve this:\n1. Write: 1...5 => ... or 1..<5 => ...", errorSpanAtCurrentToken());
                        return recoverFromBadMatch();
                    }
                    auto geLo = std::make_shared<ASTBinaryExpression>(disc, TokenTypes::GreaterEqual, lo);
                    auto leHi = std::make_shared<ASTBinaryExpression>(
                        disc, exclusive ? TokenTypes::LessThan : TokenTypes::LessEqual, hi);
                    one = std::make_shared<ASTBinaryExpression>(geLo, TokenTypes::LogicalAnd, leHi);
                } else {
                    one = std::make_shared<ASTBinaryExpression>(disc, TokenTypes::Equals, lo);
                }
            }
            if (one) {
                cond = cond ? std::make_shared<ASTBinaryExpression>(cond, TokenTypes::LogicalOr, one) : one;
            }
            if (currentToken.getType() == TokenTypes::Comma) {
                eat(TokenTypes::Comma);
                while (currentToken.getType() == TokenTypes::Newline) eat(TokenTypes::Newline);
                continue;
            }
            break;
        }
        if (isDefault && cond) {
            console.reportError(Console::SYNTAX_ERROR, "'_' cannot be combined with other patterns in one arm",
                "To resolve this:\n1. Give '_' its own arm, last", span);
            return recoverFromBadMatch();
        }

        eat(TokenTypes::Arrow, "Expected '=>' after the match pattern.");
        while (currentToken.getType() == TokenTypes::Newline) eat(TokenTypes::Newline);

        auto value = parseExpression();
        if (!value) {
            console.reportError(Console::SYNTAX_ERROR, "Expected a value after '=>' in a match expression",
                "To resolve this:\n1. Write: pattern => value", errorSpanAtCurrentToken());
            return recoverFromBadMatch();
        }
        if (isDefault) defaultValue = value;
        else arms.emplace_back(cond, value);
        skipBlank();
    }
    eat(TokenTypes::RightBrace, "Expected '}' to close the match body.");

    if (!defaultValue) {
        console.reportError(Console::SYNTAX_ERROR, "A match expression needs a default arm",
            "To resolve this:\n1. Add a last arm: _ => value", span);
        return disc;
    }

    std::shared_ptr<Statement> result = defaultValue;
    for (auto it = arms.rbegin(); it != arms.rend(); ++it) {
        auto ternary = std::make_shared<ASTTernaryExpression>(it->first, it->second, result);
        ternary->setSpan(span);
        result = ternary;
    }
    return result;
}

std::shared_ptr<Statement> Parser::parseTernaryExpression() {
    std::shared_ptr<Statement> condition = logicalOrExpression(); // Fixed: should start with lowest precedence

    // Null-coalescing `a ?? b`: binds looser than `||` and all arithmetic/comparison operators
    // (so `m.get(k) ?? 0 - 1` is `m.get(k) ?? (0 - 1)`), but tighter than `?:`.
    // Left-associative loop; `a ?? b ?? c` yields the same value either way.
    while (currentToken.getType() == TokenTypes::NullCoalescing) {
        Token opToken = currentToken;
        eat(TokenTypes::NullCoalescing);
        std::shared_ptr<Statement> right = logicalOrExpression();
        condition = makeBinary(condition, opToken, right);
    }

    if (currentToken.getType() == TokenTypes::QuestionMark) {
        Token qTok = currentToken;
        eat(TokenTypes::QuestionMark);
        std::shared_ptr<Statement> truthy = parseExpression();
        eat(TokenTypes::Colon);
        std::shared_ptr<Statement> falsey = parseExpression();
        if (!condition || !truthy || !falsey) return nullptr;
        auto ternary = std::make_shared<ASTTernaryExpression>(condition, truthy, falsey);
        ternary->setSpan(FileSpan(qTok.getLine(), qTok.getColumn(), qTok.getLine(), qTok.getColumn(), qTok.getFilePath()));
        return ternary;
    }

    return condition;
}

// Arithmetic / shift / bitwise binary operators, by precedence-climbing (lowest to highest):
//     level 0: |      level 1: ^      level 2: &
//     level 3: << >>  level 4: + -    level 5: * / %
// Same ordering as Rust (and C, except that comparisons sit below the bitwise operators, see
// comparisonExpression(), so `x & m == 0` means `(x & m) == 0`). All levels are left-associative.
// Previously `* / % & | ^ << >>` shared ONE level, so `1 + 2 << 3` parsed as `1 + (2 << 3)` and
// `1 | 6 ^ 3 & 2` as `((1 | 6) ^ 3) & 2`.
std::shared_ptr<Statement> Parser::parseBinaryExpression() {
    auto levelOf = [](TokenTypes t) -> int {
        switch (t) {
            case TokenTypes::BitwiseOr:   return 0;
            case TokenTypes::BitwiseXor:  return 1;
            case TokenTypes::BitwiseAnd:  return 2;
            case TokenTypes::ShiftLeft:
            case TokenTypes::ShiftRight:  return 3;
            case TokenTypes::Plus:
            case TokenTypes::Minus:       return 4;
            case TokenTypes::Multiply:
            case TokenTypes::Divide:
            case TokenTypes::Modulo:      return 5;
            default:                      return -1;
        }
    };

    std::function<std::shared_ptr<Statement>(int)> climb = [&](int minLevel) -> std::shared_ptr<Statement> {
        std::shared_ptr<Statement> left = parseAs();
        for (;;) {
            const int lvl = levelOf(currentToken.getType());
            if (lvl < minLevel) break;              // also covers lvl == -1 (not a binary operator)
            Token opToken = currentToken;
            eat(opToken.getType());
            std::shared_ptr<Statement> right = climb(lvl + 1);   // lvl + 1 => left-associative
            left = makeBinary(left, opToken, right);
        }
        return left;
    };
    return climb(0);
}

// Logical OR (lowest precedence)
std::shared_ptr<Statement> Parser::logicalOrExpression() {
    std::shared_ptr<Statement> left = logicalAndExpression();

    while (currentToken.getType() == TokenTypes::LogicalOr) {
        Token opToken = currentToken;
        eat(TokenTypes::LogicalOr);
        std::shared_ptr<Statement> right = logicalAndExpression(); // Fixed: correct for left-associativity
        left = makeBinary(left, opToken, right);
    }

    return left;
}

// Logical AND
std::shared_ptr<Statement> Parser::logicalAndExpression() {
    std::shared_ptr<Statement> left = comparisonExpression();

    while (currentToken.getType() == TokenTypes::LogicalAnd) {
        Token opToken = currentToken;
        eat(TokenTypes::LogicalAnd);
        std::shared_ptr<Statement> right = comparisonExpression(); // Fixed: correct for left-associativity
        left = makeBinary(left, opToken, right);
    }

    return left;
}

// Comparison operators (below all arithmetic/shift/bitwise operators)
std::shared_ptr<Statement> Parser::comparisonExpression() {
    std::shared_ptr<Statement> left = parseBinaryExpression(); // Fixed: call addition/subtraction level

    while (currentToken.getType() == TokenTypes::Equals || currentToken.getType() == TokenTypes::NotEquals ||
           currentToken.getType() == TokenTypes::LessThan || currentToken.getType() == TokenTypes::LessEqual ||
           currentToken.getType() == TokenTypes::GreaterThan || currentToken.getType() == TokenTypes::GreaterEqual) {
        Token operationTok = currentToken;
        TokenTypes op = currentToken.getType();
        
        if (op == TokenTypes::Equals) {
            eat(TokenTypes::Equals);
        } else if (op == TokenTypes::NotEquals) {
            eat(TokenTypes::NotEquals);
        } else if (op == TokenTypes::LessThan) {
            eat(TokenTypes::LessThan);
        } else if (op == TokenTypes::LessEqual) {
            eat(TokenTypes::LessEqual);
        } else if (op == TokenTypes::GreaterThan) {
            eat(TokenTypes::GreaterThan);
        } else if (op == TokenTypes::GreaterEqual) {
            eat(TokenTypes::GreaterEqual);
        }

        std::shared_ptr<Statement> right = parseBinaryExpression(); // Fixed: call same level
        left = makeBinary(left, operationTok, right);
    }

    return left;
}

// Kept for the header declaration; all binary operators now go through parseBinaryExpression().
std::shared_ptr<Statement> Parser::term() {
    return parseBinaryExpression();
}

// Rest of the methods remain the same...
std::shared_ptr<Statement> Parser::parseUnaryExpression() {
    if (currentToken.getType() == TokenTypes::Plus ||
        currentToken.getType() == TokenTypes::Minus ||
        currentToken.getType() == TokenTypes::LogicalNot ||
        currentToken.getType() == TokenTypes::Tilde ||
        currentToken.getType() == TokenTypes::Increment ||
        currentToken.getType() == TokenTypes::Decrement ||
        currentToken.getType() == TokenTypes::Multiply ||
        currentToken.getType() == TokenTypes::BitwiseAnd
    ) {
        TokenTypes op = currentToken.getType();
        eat(op);

        // `*p = v;` -- stop parseIdentifier from swallowing `p = v` as an assignment to `p`.
        if (op == TokenTypes::Multiply && currentToken.getType() == TokenTypes::Identifier) {
            g_deferAssignmentToUnary = true;
        }
        auto operand = parseUnaryExpression();
        g_deferAssignmentToUnary = false;
        if (!operand) return nullptr;   // syntax error already reported; the code below dereferences operand

        // `*p = v;`, `*p += v;` ... -> store through the pointer.
        if (op == TokenTypes::Multiply && operand &&
            isAssignmentExpression(currentToken.getType()) &&
            currentToken.getType() != TokenTypes::Increment &&
            currentToken.getType() != TokenTypes::Decrement) {
            auto deref = std::make_shared<Dereference>(operand, "");
            return parseAssignment(deref);
        }
        
        if (op == TokenTypes::Plus) {
            return operand;
        } else if (op == TokenTypes::Minus) {
            if (auto integerLiteral = std::dynamic_pointer_cast<IntegerLiteral>(operand)) {
                integerLiteral->value = -integerLiteral->value; 
                return operand;
            } else if (auto floatLiteral = std::dynamic_pointer_cast<FloatLiteral>(operand)) {
                floatLiteral->value = -floatLiteral->value; 
                return operand;
            }
        } else if (op == TokenTypes::LogicalNot) {
            if (auto boolLiteral = std::dynamic_pointer_cast<BoolLiteral>(operand)) {
                boolLiteral->value = !boolLiteral->value; 
                return operand;
            }
        } else if (op == TokenTypes::Tilde) {
            if (auto integerLiteral = std::dynamic_pointer_cast<IntegerLiteral>(operand)) {
                integerLiteral->value = ~integerLiteral->value;
                return operand;
            }
        } else if (op == TokenTypes::BitwiseAnd) {
            if (auto variable = std::dynamic_pointer_cast<GetVariable>(operand)) {
                return std::make_shared<ReferenceTo>(variable->getName());   // ← return directly
            } else if (auto access = std::dynamic_pointer_cast<Access>(operand)) {
                return std::make_shared<ReferenceTo>(access);                // ← return directly
            } else {
                console.reportError(Console::SEMANTIC_ERROR,
                    "Cannot get the reference of a symbol that isn't a variable '"
                    + operand->toString() + "'.",
                    FileSpan(previousToken.getLine(), previousToken.getColumn(),
                             previousToken.getLine(), previousToken.getColumn(), previousToken.getFilePath()));
                return nullptr;
            }
        }

        return std::make_shared<ASTUnaryExpression>(op, operand, ASTUnaryExpression::Position::Prefix);
    }

    auto expr = factor();

    while (currentToken.getType() == TokenTypes::Increment ||
           currentToken.getType() == TokenTypes::Decrement) {
        TokenTypes op = currentToken.getType();
        eat(op);
        if (!expr) return nullptr;
        expr = std::make_shared<ASTUnaryExpression>(op, expr, ASTUnaryExpression::Position::Postfix);
    }

    return expr;
}

// Handles `expr as T` — binds looser than unary operators (`&x as T` = `(&x) as T`)
// but tighter than binary (`a + b as T` = `a + (b as T)`). Rust/Swift/C++ all agree.
std::shared_ptr<Statement> Parser::parseAs() {
    const Token asStartToken = currentToken;
    std::shared_ptr<Statement> expr = parseUnaryExpression();

    while (currentToken.getType() == TokenTypes::As) {
        eat(TokenTypes::As);
        // parseType() leaves a '*' that is followed by an operand (`x as float * scale`) unconsumed,
        // so term() sees it as a multiplication.
        std::vector<std::string> typeToCastTo = parseType();
        std::shared_ptr<Type> type = resolveType(typeToCastTo);
        if (!expr) continue;   // keep consuming the `as T` so the parser makes progress; the error is already reported
        auto castNode = std::make_shared<ASTCast>(expr, type);
        // A cast node used to carry no span, so span-based passes (the `safe` region test) never saw it.
        castNode->setSpan(FileSpan(asStartToken.getLine(), asStartToken.getColumn(),
                                   previousToken.getLine(), previousToken.getColumn(), asStartToken.getFilePath()));
        expr = castNode;
    }

    return expr;
}

// Reads an integer literal token whether the lexer stored it in the variant or as text.
static int64_t literalToInt(const Token& t, int base) {
    try {
        if (auto v = std::get_if<int64_t>(&t.getVariantValue())) return *v;
        std::string s = t.getValue();
        if (s.size() > 2 && s[0] == '0' &&
            (s[1]=='x'||s[1]=='X'||s[1]=='b'||s[1]=='B'||s[1]=='o'||s[1]=='O'))
            s = s.substr(2);
        return static_cast<int64_t>(std::stoull(s, nullptr, base));
    } catch (const std::exception&) {
        console.reportError(Console::SYNTAX_ERROR, "Invalid numeric literal '" + t.getValue() + "'.",
            FileSpan(t.getLine(), t.getColumn(), t.getLine(), t.getColumn(), t.getFilePath()));
        return 0;
    }
}

std::shared_ptr<Statement> Parser::factor() {
    Token startToken = currentToken;
    DEBUG_LOG("Factoring a '" + getTokenTypeName(currentToken.getType()) + "' with value '" + currentToken.getValue() + "'.");

    std::shared_ptr<Statement> left;

    if (currentToken.getType() == TokenTypes::IntegerLiteral) {
        eat(TokenTypes::IntegerLiteral);
        left = std::make_shared<IntegerLiteral>(literalToInt(previousToken, 10));
    }


   else if (currentToken.getType() == TokenTypes::FloatLiteral) {
        eat(TokenTypes::FloatLiteral);
        // The lexer stores float literals as a double in the token's variant, not as text,
        // so getValue() would return an empty string (-> 0.0). Read the double instead.
        std::string value;
        if (std::holds_alternative<double>(previousToken.getVariantValue())) {
            char buf[64];
            std::snprintf(buf, sizeof(buf), "%.17g", previousToken.getFloatValue());
            value = buf;
        } else {
            value = previousToken.getValue();
        }

        bool isFloat = false;
        bool isDouble = false;
        bool isLong = false;

        if (!value.empty()) {
            char last = value.back();
            if (last == 'f' || last == 'F') {
                isFloat = true;
                value.pop_back();
            } else if (last == 'd' || last == 'D') {
                isDouble = true;
                value.pop_back();
            } else if (last == 'l' || last == 'L') {
                isLong = true;
                value.pop_back();
            }
        }

        __float128 f128_value = strtoflt128(value.c_str(), nullptr);
        auto floatStmt = std::make_shared<FloatLiteral>(f128_value);
        floatStmt->isFloat32 = isFloat;
        floatStmt->isFloat64 = isDouble;
        floatStmt->isFloat80 = isLong;

        left = floatStmt;
    }

    else if (currentToken.getType() == TokenTypes::HexLiteral) {
        eat(TokenTypes::HexLiteral);
        left = std::make_shared<IntegerLiteral>(literalToInt(previousToken, 16));
    }

    else if (currentToken.getType() == TokenTypes::OctalLiteral) {
        eat(TokenTypes::OctalLiteral);
        left = std::make_shared<IntegerLiteral>(literalToInt(previousToken, 8));
    }

    else if (currentToken.getType() == TokenTypes::BinaryLiteral) {
        eat(TokenTypes::BinaryLiteral);
        left = std::make_shared<IntegerLiteral>(literalToInt(previousToken, 2));
    }

    else if (currentToken.getType() == TokenTypes::BigInt) {
        eat(TokenTypes::BigInt);
        left = std::make_shared<ASTBigInt>(previousToken.getValue()); // Assuming BigInt is your arbitrary-precision type
    }

    else if (currentToken.getType() == TokenTypes::StringLiteral) {
        left = std::make_shared<StringLiteral>(parseStringLiteral());
    }

    else if (currentToken.getType() == TokenTypes::TemplateHead) {
        // `text ${expr} text ...` (interpolated template string)
        left = parseStringTemplate();
        if (!left) {
            left = std::make_shared<Invalid>();
        }
    }

    else if (currentToken.getType() == TokenTypes::TemplateTail) {
        eat(TokenTypes::TemplateTail);
        left = std::make_shared<StringLiteral>(previousToken.getU32Value());
    }
    
    else if (currentToken.getType() == TokenTypes::BitwiseAnd) {
        eat(TokenTypes::BitwiseAnd);
        if (currentToken.getType() == TokenTypes::Identifier) {
            std::string varName = currentToken.getValue();
            eat(TokenTypes::Identifier);
            left = std::make_shared<AddressOf>(varName);
        }
    } else if (currentToken.getType() == TokenTypes::Nullptr) {
        eat(TokenTypes::Nullptr);
        left = std::make_shared<Nullptr>();
    } else if (currentToken.getType() == TokenTypes::Null) {
        eat(TokenTypes::Null);
        left = std::make_shared<Null>();
    }

    // `move(a) function(x: T) => R { ... }` as an expression (`let c: closure(T) => R = move(a) function(...) ...`).
    // `move` is a keyword only for `move ( <identifier> ) function (`; any other use of the name stays an ordinary call.
    // The lambda is parsed exactly like an anonymous function and then marked as a move closure, the same two fields
    // parseMoveFunction sets for the statement form.
    else if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "move" &&
             lexer.peekToken(1).getType() == TokenTypes::LeftParen &&
             lexer.peekToken(2).getType() == TokenTypes::Identifier &&
             lexer.peekToken(3).getType() == TokenTypes::RightParen &&
             lexer.peekToken(4).getType() == TokenTypes::Function &&
             lexer.peekToken(5).getType() == TokenTypes::LeftParen) {
        eat(TokenTypes::Identifier);                       // the contextual keyword `move`
        eat(TokenTypes::LeftParen);
        const std::string arenaName = currentToken.getValue();
        eat(TokenTypes::Identifier);
        eat(TokenTypes::RightParen);
        eat(TokenTypes::Function);
        left = parseLambdaFunction();
        if (auto decl = std::dynamic_pointer_cast<FunctionDeclaration>(left)) {
            decl->isMove = true;
            decl->moveArena = arenaName;
        }
    }

    // Anonymous function expression: `function(a: T) => R { ... }` / `fn<T>(a: T) => R { ... }`.
    // A named declaration (`function name(...)`) is a statement and never reaches here.
    else if (currentToken.getType() == TokenTypes::Function &&
             (lexer.peekToken(1).getType() == TokenTypes::LeftParen ||
              lexer.peekToken(1).getType() == TokenTypes::LessThan)) {
        eat(TokenTypes::Function);
        int i = 0;
        if (currentToken.getType() == TokenTypes::LessThan && tryParseTypeParametersLookahead(i)) {
            parameterType paramTypes = parseTypeParametersForDeclaration();
            left = parseLambdaFunction("", paramTypes);
        } else {
            left = parseLambdaFunction();
        }
    }

    else if (currentToken.getType() == TokenTypes::New) {
        eat(TokenTypes::New);
        // `new(arena) T(args)`: allocate from an arena instead of the heap
        std::shared_ptr<Statement> newAllocator;
        if (currentToken.getType() == TokenTypes::LeftParen) {
            eat(TokenTypes::LeftParen);
            newAllocator = parseExpression();
            eat(TokenTypes::RightParen, "Expected ')' after the allocator of 'new'.");
        }
        std::string typeName = currentToken.getValue();
        eat(TokenTypes::Identifier, "Expected a type name after 'new'.");
        while (currentToken.getType() == TokenTypes::Dot) {
            eat(TokenTypes::Dot);
            typeName += "." + currentToken.getValue();
            eat(TokenTypes::Identifier, "Expected a type name after '.'.");
        }
        // `new Box<int>(args)`: spell the instance like a generic call does (`Box_int`); the semantic pass then
        // instantiates the generic class/struct (ObjectConstructorStatement::express).
        if (currentToken.getType() == TokenTypes::LessThan) {
            std::vector<std::string> typeParams = parseTypeParametersForCall();
            if (typeParams.empty()) {
                console.reportError(Console::SYNTAX_ERROR, "Invalid generic type parameters after 'new " + typeName + "'",
                    "To resolve this:\n1. Verify generic type syntax: `new Box<int>(...)`", errorSpanAtCurrentToken());
            } else {
                typeName = generateSpecializedNameForCall(typeName, typeParams);
            }
        }
        // `new T[count](args)`: an array of `count` elements, each constructed with the same arguments
        std::shared_ptr<Statement> newCount;
        if (currentToken.getType() == TokenTypes::LeftBracket) {
            eat(TokenTypes::LeftBracket);
            newCount = parseExpression();
            eat(TokenTypes::RightBracket, "Expected ']' after the element count of 'new'.");
        }
        std::vector<std::shared_ptr<Statement>> newArgs;
        if (currentToken.getType() == TokenTypes::LeftParen)
            newArgs = parseArguments();
        else if (currentToken.getType() == TokenTypes::LeftBrace)
            newArgs = parseArguments(TokenTypes::LeftBrace, TokenTypes::RightBrace, TokenTypes::Colon);
        auto newStmt = std::make_shared<NewStatement>(typeName, newArgs, newCount);
        newStmt->allocator = newAllocator;
        left = newStmt;
    }

    // `match (x) { pattern => value, ..., _ => value }` used as a value (statement form is handled in parseStatement).
    else if (isMatchExpressionAhead()) {
        left = parseMatchExpression();
    }

    else if (currentToken.getType() == TokenTypes::Identifier) {
        left = parseIdentifier();
        DEBUG_LOG("Parsed the identifier and got " + left->toString() + "'.");
    }

    // `{ field: value, ... }`: a struct literal whose type comes from the expected type
    // (`let c: T = { ... }`, a field initialiser, a parameter). See ObjectLiteralStatement.
    else if (currentToken.getType() == TokenTypes::LeftBrace) {
        auto fields = parseArguments(TokenTypes::LeftBrace, TokenTypes::RightBrace, TokenTypes::Colon);
        left = std::make_shared<ObjectLiteralStatement>(fields);
    }

    else if (currentToken.getType() == TokenTypes::LeftBracket) {
        eat(TokenTypes::LeftBracket);  
        std::vector<std::shared_ptr<Statement>> items;

        while (currentToken.getType() != TokenTypes::RightBracket) {
            items.push_back(parseExpression());
            if (currentToken.getType() == TokenTypes::Comma) {
                eat(TokenTypes::Comma);
            } else {
                break;
            }
        }

        eat(TokenTypes::RightBracket);  
        left = std::make_shared<Array>(items);
    }

    else if (currentToken.getType() == TokenTypes::LeftParen || currentToken.getType() == TokenTypes::LessThan) {
        int i = 0;
        if (tryParseTypeParametersLookahead(i)) {
            parameterType paramTypes = parseTypeParametersForDeclaration();
            if (checkIfLambdaExpression()) {
                left = parseLambdaFunction("", paramTypes);
            }
        } else if (checkIfLambdaExpression()) {
            left = parseLambdaFunction();
        } else {
            eat(TokenTypes::LeftParen);
            left = parseExpression();
            eat(TokenTypes::RightParen);
        }
    } 
    
    else if (currentToken.getType() == TokenTypes::Character) {
        // `''` has no character: indexing [0] of the empty value was undefined behaviour.
        const auto charValue = currentToken.getU32Value();
        char32_t value = 0;
        if (charValue.empty()) {
            console.reportError(Console::SYNTAX_ERROR, "Empty character literal.",
                FileSpan(currentToken.getLine(), currentToken.getColumn(),
                         currentToken.getLine(), currentToken.getColumn(), currentToken.getFilePath()));
        } else {
            value = charValue[0];
        }
        eat(TokenTypes::Character);
        left = std::make_shared<CharacterLiteral>(value);
    }
    
    else if (currentToken.getType() == TokenTypes::False) {
        eat(TokenTypes::False);
        left = std::make_shared<BoolLiteral>(false);
    }
    
    else if (currentToken.getType() == TokenTypes::True) {
        eat(TokenTypes::True);
        left = std::make_shared<BoolLiteral>(true);
    
    }

    if (!left) {
        console.reportError(Console::SYNTAX_ERROR, "Unexpected token '" + currentToken.getValue() + "' in expression.",
            FileSpan(currentToken.getLine(), currentToken.getColumn(),
                     currentToken.getLine(), currentToken.getColumn() + std::max<size_t>(1, currentToken.getValue().size()) - 1,
                     currentToken.getFilePath()));
        // consume it so the parser always makes progress
        if (currentToken.getType() != TokenTypes::EOI) {
            previousToken = currentToken;
            currentToken = lexer.getNextToken();
        }
        return nullptr;
    }

    left->setPosition(startToken, currentToken);

    return left;
}

} // namespace Omniscript