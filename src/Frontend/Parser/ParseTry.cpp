// src\Parser\ParseTry.cpp
#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/TryStatement.h>
#include <cctype>

namespace Omniscript {

namespace {

// Source text of one token of a catch type (`Error`, `char*`, `Box<int>`). Prefers the lexeme; the few
// punctuation tokens a type can contain are spelled out in case the lexer leaves their value empty.
bool catchTypeTokenText(const Token& t, std::string& out) {
    out = t.getValue();
    if (!out.empty()) return true;
    switch (t.getType()) {
        case TokenTypes::Multiply:     out = "*"; return true;
        case TokenTypes::BitwiseAnd:   out = "&"; return true;
        case TokenTypes::LeftBracket:  out = "["; return true;
        case TokenTypes::RightBracket: out = "]"; return true;
        case TokenTypes::LeftParen:    out = "("; return true;
        case TokenTypes::RightParen:   out = ")"; return true;
        default: return false;
    }
}

FileSpan spanOfToken(const Token& t) {
    FileSpan s;
    s.start.line = t.getLine();
    s.start.col = t.getColumn();
    s.start.filePath = t.getFilePath();
    size_t len = t.getValue().size();
    if (len == 0) len = 1;
    s.end.line = s.start.line;
    s.end.col = s.start.col + len;
    s.end.filePath = s.start.filePath;
    return s;
}

} // namespace

// try { ... } catch (e: T) { ... } catch (e: U) { ... } catch { ... }
// `try` is a contextual keyword (only before `{`). Clauses are tried in order; the catch-all must come last.
// Each typed clause is lowered here to `let e: T;` (parsed from text, like parseArena) plus its block; the IR
// generator moves the thrown value into that variable when the clause's type matches.
std::shared_ptr<Statement> Parser::parseTry() {
    const Token startToken = currentToken;

    eat(TokenTypes::Identifier);   // the contextual keyword `try`

    auto bodyStmt = parseBlock();
    auto body = std::dynamic_pointer_cast<BlockStatement>(bodyStmt);
    if (!body) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected a block after 'try', found '%s'",
                       getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    // `catch` may sit on the line after the closing brace.
    auto atCatch = [&]() -> bool {
        if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "catch") return true;
        if (currentToken.getType() != TokenTypes::Newline) return false;
        int k = 1;
        while (lexer.peekToken(k).getType() == TokenTypes::Newline) ++k;
        const Token t = lexer.peekToken(k);
        return t.getType() == TokenTypes::Identifier && t.getValue() == "catch";
    };

    std::vector<CatchClause> clauses;
    while (atCatch()) {
        while (currentToken.getType() == TokenTypes::Newline) eat(TokenTypes::Newline);

        const Token catchToken = currentToken;
        eat(TokenTypes::Identifier);   // `catch`

        CatchClause clause;
        clause.span = spanOfToken(catchToken);

        if (currentToken.getType() == TokenTypes::LeftParen) {
            eat(TokenTypes::LeftParen);

            clause.varName = currentToken.getValue();
            eat(TokenTypes::Identifier, expectedIdentifierMessage("catch variable"));

            if (currentToken.getType() != TokenTypes::Colon) {
                SYNTAX_ERROR_AT_TOKEN_F("A catch variable needs a type: catch (%s: Type). Use 'catch { }' to catch anything",
                               clause.varName.c_str());
                return nullptr;
            }
            eat(TokenTypes::Colon);

            std::string typeText;
            int depth = 0;
            for (;;) {
                const TokenTypes tt = currentToken.getType();
                if (tt == TokenTypes::EOI || tt == TokenTypes::Newline ||
                    tt == TokenTypes::LeftBrace || tt == TokenTypes::Semicolon) break;
                if (tt == TokenTypes::RightParen && depth == 0) break;
                if (tt == TokenTypes::LeftParen) ++depth;
                else if (tt == TokenTypes::RightParen) --depth;

                std::string text;
                if (!catchTypeTokenText(currentToken, text)) {
                    SYNTAX_ERROR_AT_TOKEN_F("Unexpected '%s' in the type of catch variable '%s'",
                                   getTokenTypeName(tt).c_str(), clause.varName.c_str());
                    return nullptr;
                }
                const bool wordAfterWord = !typeText.empty() && std::isalnum(static_cast<unsigned char>(typeText.back())) &&
                                           std::isalnum(static_cast<unsigned char>(text.front()));
                if (wordAfterWord) typeText += ' ';
                typeText += text;
                eat(tt);
            }
            if (typeText.empty()) {
                SYNTAX_ERROR_AT_TOKEN_F("Expected a type after '%s:' in catch", clause.varName.c_str());
                return nullptr;
            }
            eat(TokenTypes::RightParen);

            // `let e: T;`, parsed by an ordinary Parser over that text (see parseArena).
            const std::string prologue = "let " + clause.varName + ": " + typeText + ";\n";
            Lexer prologueLexer(prologue, startToken.getFilePath());
            Parser prologueParser(prologueLexer);
            clause.decl = prologueParser.parseStatement();
            if (!clause.decl) {
                REPORT_ERROR_WITH_SPAN(
                    Console::SYNTAX_ERROR,
                    "Could not declare catch variable '" + clause.varName + "' with type '" + typeText + "'",
                    clause.span
                );
                return nullptr;
            }
            clause.decl->setPosition(catchToken, catchToken);   // errors point at `catch`, not at helper text
        }

        auto clauseBody = std::dynamic_pointer_cast<BlockStatement>(parseBlock());
        if (!clauseBody) {
            SYNTAX_ERROR_AT_TOKEN_F("Expected a block after 'catch', found '%s'",
                           getTokenTypeName(currentToken.getType()).c_str());
            return nullptr;
        }
        clause.body = clauseBody;
        clauses.push_back(std::move(clause));
    }

    if (clauses.empty()) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected 'catch' after the try block, found '%s'",
                       getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    auto stmt = std::make_shared<TryStatement>(body, std::move(clauses));
    stmt->setPosition(startToken, previousToken);
    return stmt;
}

// throw <expression>;
// `throw` is a contextual keyword (see parseStatement); the value can be any expression, its type is what a
// catch clause matches on.
std::shared_ptr<Statement> Parser::parseThrow() {
    const Token startToken = currentToken;

    eat(TokenTypes::Identifier);   // the contextual keyword `throw`

    switch (currentToken.getType()) {
        case TokenTypes::Semicolon:
        case TokenTypes::Newline:
        case TokenTypes::RightBrace:
        case TokenTypes::EOI:
            SYNTAX_ERROR_AT_TOKEN_F("Expected a value after 'throw', found '%s'",
                           getTokenTypeName(currentToken.getType()).c_str());
            return nullptr;
        default:
            break;
    }

    auto value = parseExpression();
    if (!value) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected an expression after 'throw', found '%s'",
                       getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    auto stmt = std::make_shared<ThrowStatement>(value);
    stmt->setPosition(startToken, previousToken);
    return stmt;
}

} // namespace Omniscript