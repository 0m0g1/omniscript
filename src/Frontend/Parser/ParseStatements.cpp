// src\Parser\ParseStatements.cpp
#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/DeleteStatement.h>
#include <omniscript/Statements/DeferStatement.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/TryStatement.h>
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Semantic/FunctionAttributes.h>
#include <omniscript/Safety/SafeRegions.h>

namespace Omniscript {
// Parse a single statement
std::shared_ptr<Statement> Parser::parseStatement(bool checkForTerminalChar) {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    std::shared_ptr<Statement> statement;

    #ifdef DEBUG
        // If we are in debug mode, show all of the tokens being parsed
        std::string message = "The lexer got token '" + getTokenTypeName(currentToken.getType()) +
                            "' with value '" + currentToken.getValue() + 
                            "' at line: " + std::to_string(currentToken.getLine()) + 
                            " column: " + std::to_string(currentToken.getColumn());
        DEBUG_LOG(message); 
    #endif

    // "Simple" statements have no body and nothing contextual about them: the formatter may append a missing `;`.
    bool simpleStatement = false;
    switch (currentToken.getType()) {
        case TokenTypes::Assign:
        case TokenTypes::Volatile:
        case TokenTypes::Delete:
        case TokenTypes::Let:
        case TokenTypes::Const:
        case TokenTypes::Return:
        case TokenTypes::Break:
        case TokenTypes::Continue:
        case TokenTypes::Import:
        case TokenTypes::Include:
        case TokenTypes::Module:
        case TokenTypes::Multiply:
        case TokenTypes::BitwiseAnd:
        case TokenTypes::LogicalNot:
        case TokenTypes::Tilde:
        case TokenTypes::Minus:
        case TokenTypes::Plus:
        case TokenTypes::Increment:
        case TokenTypes::Decrement:
        case TokenTypes::False:
        case TokenTypes::True:
        case TokenTypes::IntegerLiteral:
        case TokenTypes::FloatLiteral:
        case TokenTypes::StringLiteral:
        case TokenTypes::TemplateTail:
            simpleStatement = true;
            break;
        case TokenTypes::Identifier: {
            const std::string w = currentToken.getValue();
            simpleStatement = !(w == "do" || w == "switch" || w == "match" || w == "defer" || w == "arena" || w == "try" ||
                                (w == "move" && lexer.peekToken(1).getType() == TokenTypes::LeftParen &&
                                                lexer.peekToken(4).getType() == TokenTypes::Function) ||
                                w == "naked" || w == "interrupt" || w == "packed" || w == "export" ||
                                (w == "interface" && lexer.peekToken(1).getType() == TokenTypes::Identifier &&
                                                     lexer.peekToken(2).getType() == TokenTypes::LeftBrace) ||
                                (w == "safe" && (lexer.peekToken(1).getType() == TokenTypes::LeftBrace ||
                                                 lexer.peekToken(1).getType() == TokenTypes::Function)));
            break;
        }
        default:
            break;
    }

    // `safe { ... }` and `safe function f() { ... }`: `safe` is a contextual keyword, only before `{` or `function`
    // (so `safe = 1`, `safe(x)` and `safe.x` stay ordinary uses of the name). The construct is then parsed as the
    // plain block / function; its source region is recorded below so later passes can apply the safe rules to it.
    bool safePrefix = false;
    Token safeStartToken;
    if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "safe" &&
        (lexer.peekToken(1).getType() == TokenTypes::LeftBrace || lexer.peekToken(1).getType() == TokenTypes::Function)) {
        safePrefix = true;
        safeStartToken = currentToken;
        eat(TokenTypes::Identifier);   // the contextual keyword `safe`
    }

    switch (currentToken.getType()) {
        case TokenTypes::Include:
            statement = parseInclude();
            break;
        case TokenTypes::Import:
            statement = parseModuleImport();
            break;
        case TokenTypes::Module:
            statement = parseModule();
            break;
        case TokenTypes::Assign:
            statement = parseAssignment();
            break;
        case TokenTypes::Extern:
            statement = parseExternFunction();
            break;
        case TokenTypes::Intrinsic:
            statement = parseIntrinsicFunction();
            break;
        case TokenTypes::Volatile:
            eat(TokenTypes::Volatile, [&]() {
                SYNTAX_ERROR_AT_TOKEN_F("Expected 'volatile' keyword, found '%s'", 
                              getTokenTypeName(currentToken.getType()).c_str());
            });
            statement = parseAssignment();
            if (auto assign = std::dynamic_pointer_cast<AssignVariable>(statement)) {
                assign->isVolatile = true;
            } else if (statement) {
                REPORT_ERROR_WITH_SPAN(
                    Console::SYNTAX_ERROR,
                    "Volatile keyword can only be applied to variable assignments",
                    span
                );
                statement = nullptr;
            }
            break;
        case TokenTypes::Function:
            statement = parseFunctionDeclaration("", {});
            break;
        case TokenTypes::Delete:
            statement = parseDelete();
            break;
        case TokenTypes::Identifier: {
            // `do` and `switch` are contextual keywords: only treated as statements when followed by
            // `{` / `(`, so existing code that uses them as ordinary names keeps working.
            const std::string word = currentToken.getValue();
            if (word == "do" && lexer.peekToken(1).getType() == TokenTypes::LeftBrace) {
                statement = parseDoWhile();
                break;
            }
            if (word == "switch" && lexer.peekToken(1).getType() == TokenTypes::LeftParen) {
                statement = parseSwitch();
                break;
            }
            if (word == "match" && lexer.peekToken(1).getType() == TokenTypes::LeftParen) {
                statement = parseMatch();
                break;
            }
            // `naked function f() { }` / `interrupt function isr(frame: void*) { }` (several may be stacked):
            // contextual keywords, only when they lead up to `function`. They are recorded in the attribute
            // registry under the function's name and applied when the function is registered.
            {
                auto isAttribute = [](const std::string& w) { return w == "naked" || w == "interrupt"; };
                if (isAttribute(word)) {
                    int k = 1;
                    while (lexer.peekToken(k).getType() == TokenTypes::Identifier && isAttribute(lexer.peekToken(k).getValue())) ++k;
                    if (lexer.peekToken(k).getType() == TokenTypes::Function) {
                        std::vector<std::string> attributes;
                        while (currentToken.getType() == TokenTypes::Identifier && isAttribute(currentToken.getValue())) {
                            attributes.push_back(currentToken.getValue());
                            eat(TokenTypes::Identifier);
                        }
                        const std::string declaredName = lexer.peekToken(1).getValue();   // currentToken is `function`
                        statement = parseFunctionDeclaration("", {});
                        for (const auto& a : attributes) functionAttributeRegistry()[declaredName].insert(a);
                        break;
                    }
                }
            }
            // `export "C" function name(...)`: the definition is also visible under its plain C name, for code
            // outside OmniScript that looks a symbol up by name (Android's ANativeActivity_onCreate, C hosts).
            if (word == "export" && lexer.peekToken(1).getType() == TokenTypes::StringLiteral &&
                lexer.peekToken(1).getValue() == "C" && lexer.peekToken(2).getType() == TokenTypes::Function) {
                eat(TokenTypes::Identifier);      // export
                eat(TokenTypes::StringLiteral);   // "C"
                const std::string declaredName = lexer.peekToken(1).getValue();   // currentToken is `function`
                statement = parseFunctionDeclaration("", {});
                functionAttributeRegistry()[declaredName].insert("export");
                break;
            }
            // `packed struct Name { ... }`: no padding between fields (hardware tables, wire formats). Contextual
            // keyword, only when `struct` follows. Recorded by name; IRGenerator::createStructType reads it.
            if (word == "packed" && lexer.peekToken(1).getType() == TokenTypes::Struct) {
                const std::string packedName = lexer.peekToken(2).getValue();   // currentToken is `packed`
                eat(TokenTypes::Identifier);                                    // eat "packed"
                packedStructRegistry().insert(packedName);
                statement = parseStruct();
                break;
            }
            // `defer` is a keyword only when a statement follows it (`defer f();`, `defer { }`,
            // `defer delete p;`); `defer = 1`, `defer(x)` and `defer.x` stay ordinary uses of the name.
            if (word == "defer") {
                const TokenTypes next = lexer.peekToken(1).getType();
                if (next == TokenTypes::Identifier || next == TokenTypes::LeftBrace || next == TokenTypes::Delete) {
                    statement = parseDefer();
                    break;
                }
            }
            // `try { } catch (e: T) { }` and `throw <expr>;`: contextual keywords, only in those shapes, so
            // `throw = 1`, `throw[i]` and `throw++` stay ordinary uses of the name.
            if (word == "try" && lexer.peekToken(1).getType() == TokenTypes::LeftBrace) {
                statement = parseTry();
                break;
            }
            if (word == "throw") {
                const TokenTypes next = lexer.peekToken(1).getType();
                if (next != TokenTypes::Assign && next != TokenTypes::LeftBracket &&
                    next != TokenTypes::Increment && next != TokenTypes::Decrement) {
                    statement = parseThrow();
                    break;
                }
            }
            // `move(a) function f(...) { ... }` is a keyword only for `move ( <identifier> ) function`; `move(a);` and
            // every other use of the name `move` stays an ordinary call or variable.
            if (word == "move" &&
                lexer.peekToken(1).getType() == TokenTypes::LeftParen &&
                lexer.peekToken(2).getType() == TokenTypes::Identifier &&
                lexer.peekToken(3).getType() == TokenTypes::RightParen &&
                lexer.peekToken(4).getType() == TokenTypes::Function) {
                statement = parseMoveFunction();
                break;
            }
            // `arena a { ... }` is a keyword only for `arena <identifier> {`; any other use of the name stays ordinary.
            if (word == "arena" &&
                lexer.peekToken(1).getType() == TokenTypes::Identifier &&
                lexer.peekToken(2).getType() == TokenTypes::LeftBrace) {
                statement = parseArena();
                break;
            }
            // `interface Shape { area() => f64; }` and `Circle can Shape;` (Stage C1).
            if (isInterfaceAhead()) {
                statement = parseInterface();
                break;
            }
            if (isCanInterfaceAhead()) {
                statement = parseCanInterface();
                break;
            }
            // `T can + (...) => R { ... }` / `Box<T> can [] (...) => R { ... }`: operator for an already declared type.
            if (isOutOfStructOperatorAhead()) {
                statement = parseOutOfStructOperator();
                break;
            }
            if (lexer.peekToken(1).getType() == TokenTypes::Increment || 
                lexer.peekToken(1).getType() == TokenTypes::Decrement) {
                statement = parseExpression();
            } else {
                statement = parseIdentifier();
            }
            break;
        }
        case TokenTypes::Multiply:              // *ptr = value; or *foo()
        case TokenTypes::BitwiseAnd:            // &foo; (rare but legal)
        case TokenTypes::LogicalNot:            // !cond;
        case TokenTypes::Tilde:                 // ~bits;
        case TokenTypes::Minus:                 // -x;
        case TokenTypes::Plus:                  // +x;
        case TokenTypes::Increment:
        case TokenTypes::Decrement:
        case TokenTypes::False:
        case TokenTypes::True:
        case TokenTypes::IntegerLiteral:
        case TokenTypes::FloatLiteral:
        case TokenTypes::StringLiteral:
        case TokenTypes::TemplateTail:
            statement = parseExpression();
            break;
        case TokenTypes::If:
            statement = parseIfStatement();
            break;
        case TokenTypes::While:
            statement = parseWhileStatement();
            break;
        case TokenTypes::For:
            statement = parseForLoop();
            break;
        case TokenTypes::Continue:
            statement = parseContinue();
            break;
        case TokenTypes::Break:
            statement = parseBreak();
            break;
        case TokenTypes::Return:
            statement = parseReturnStatement();
            break;
        case TokenTypes::Struct:
            statement = parseStruct();
            break;
        case TokenTypes::Enum:
            statement = parseEnum();
            break;
        case TokenTypes::Namespace:
            statement = parseNamespace();
            break;
        case TokenTypes::Let:
        case TokenTypes::Const:
            statement = parseAssignment();
            break;
        case TokenTypes::Semicolon:
            // Empty statement - just consume the semicolon
            eat(TokenTypes::Semicolon);
            statement = nullptr;
            break;
        case TokenTypes::Class:
            statement = parseClass();
            break;
        case TokenTypes::Abstract:
            // Step 6b: `abstract class X { ... }`. `abstract` is only a modifier of a class or of a class member.
            if (lexer.peekToken(1).getType() == TokenTypes::Class) {
                eat(TokenTypes::Abstract);
                statement = parseClass();
                if (auto cls = std::dynamic_pointer_cast<ConstructClassPrototype>(statement)) {
                    cls->setAbstract(true);
                }
            } else {
                SYNTAX_ERROR_AT_TOKEN_F("'abstract' must be followed by 'class' here (abstract methods go inside a class body), found '%s'",
                              getTokenTypeName(lexer.peekToken(1).getType()).c_str());
                eat(TokenTypes::Abstract);
                statement = nullptr;
            }
            break;
        case TokenTypes::Type:
            statement = parseTypeDeclaration();
            break;
        case TokenTypes::Using:
            statement = parseUsingAlias();
            break;
        case TokenTypes::LessThan: {
            if (lexer.peekToken(1).getType() == TokenTypes::Identifier) {
                parameterType paramTypes = parseTypeParametersForDeclaration();
                if (paramTypes.empty()) {
                    REPORT_ERROR_WITH_SPAN(
                        Console::SYNTAX_ERROR,
                        "Invalid generic type parameters",
                        span
                    );
                    statement = nullptr;
                    break;
                }
                if (currentToken.getType() == TokenTypes::Function) {
                    statement = parseFunctionDeclaration(paramTypes);
                } else if (currentToken.getType() == TokenTypes::Let || 
                          currentToken.getType() == TokenTypes::Const) {
                    statement = parseAssignment(paramTypes);
                } else {
                    SYNTAX_ERROR_AT_TOKEN_F("Expected 'fn', 'let', or 'const' after type parameters, found '%s'", 
                                  getTokenTypeName(currentToken.getType()).c_str());
                    statement = nullptr;
                }
            } else {
                SYNTAX_ERROR_AT_TOKEN_F("Expected identifier after '<' for type parameters, found '%s'", 
                              getTokenTypeName(lexer.peekToken(1).getType()).c_str());
                statement = nullptr;
            }
            break;
        }
        case TokenTypes::LeftBrace: {
            // A bare `{ ... }` statement is a real scope: lowered to `if (true) { ... }`, the same path an
            // if-body takes, so its locals shadow, and `defer` / destructors run at the closing brace.
            const Token blockStart = currentToken;
            auto inner = parseBlock();
            auto innerBlock = std::dynamic_pointer_cast<BlockStatement>(inner);
            if (!innerBlock) {
                statement = inner;
                break;
            }
            std::vector<std::shared_ptr<Statement>> conds = {std::make_shared<BoolLiteral>(true)};
            std::vector<std::shared_ptr<BlockStatement>> bodies = {innerBlock};
            auto scoped = std::make_shared<IfStatement>(conds, bodies, nullptr);
            scoped->setPosition(blockStart, previousToken);
            statement = scoped;
            break;
        }
        case TokenTypes::RightBrace:
            // End of block - return null to indicate end
            statement = nullptr;
            break;
        case TokenTypes::Newline:
            // CRITICAL FIX: Handle newlines properly to prevent infinite loop
            eat(TokenTypes::Newline);
            statement = nullptr; // Empty line
            break;
        case TokenTypes::EOI:
            // End of input
            statement = nullptr;
            break;
        default:
            {
                std::string hint = "To resolve this:\n1. Check the line for a missing operator, ';' or closing bracket\n2. Check that the statement starts with a keyword, name or expression";
                const TokenTypes badType = currentToken.getType();
                if (badType == TokenTypes::TemplateHead || badType == TokenTypes::TemplateMiddle || badType == TokenTypes::TemplateTail) {
                    hint += "\n3. A template string (`...`) cannot follow another expression without an operator; "
                            "string prefixes such as r`...` are not supported (raw strings are r\"...\")";
                }
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Unexpected token '%s' with value '%s' in statement",
                        getTokenTypeName(badType).c_str(),
                        currentToken.getValue().c_str()),
                    hint,
                    errorSpanAtCurrentToken());
            }
            
            // Skip the rest of the broken statement, always consuming at least the bad token (no infinite loops).
            // Braces are balanced: eating only a stray '{' left its '}' to close the ENCLOSING block early, which
            // is what turned one error inside a `try` body into five. A ';', newline or an unmatched '}' (the end
            // of the enclosing block) at depth 0 stops the skip WITHOUT being consumed: the caller deals with it.
            {
                int depth = 0;
                bool first = true;
                while (currentToken.getType() != TokenTypes::EOI) {
                    const TokenTypes t = currentToken.getType();
                    if (!first && depth == 0 &&
                        (t == TokenTypes::RightBrace || t == TokenTypes::Newline || t == TokenTypes::Semicolon)) break;
                    if (t == TokenTypes::LeftBrace) ++depth;
                    else if (t == TokenTypes::RightBrace && depth > 0) --depth;
                    eat(t);
                    first = false;
                    if (depth == 0 && t == TokenTypes::RightBrace) break;   // a balanced { ... } group is finished
                }
            }
            statement = nullptr;
            break;
    }

    if (safePrefix && statement) {
        std::string safePath = safeStartToken.getFilePath();
        if (safePath.empty()) safePath = lexer.getFilePath();
        SafeRegions::add(safePath, safeStartToken.getLine(), safeStartToken.getColumn(),
                         previousToken.getLine(), previousToken.getColumn());
    }

    // Check for an optional semicolon or newline
    if (checkForTerminalChar && statement && 
        (currentToken.getType() == TokenTypes::Semicolon || 
         currentToken.getType() == TokenTypes::Newline)) {
        expectSemicolonOrNewLine();
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    // Give the statement its source span (first token .. last token) unless its own parser already set one.
    // express() copies it to the Expression, which is what error locations and debug info (-g) read.
    if (statement && !statement->getSpan().hasPosition()) {
        statement->setSpan(span);
    }

    if (statement) {
        statementRanges_.push_back({static_cast<int>(span.start.line), static_cast<int>(span.start.col),
                                    static_cast<int>(span.end.line), static_cast<int>(span.end.col), simpleStatement});
    }

    return statement;
}

// delete <expr>;
// The lexer emits TokenTypes::Delete for `delete` (after `.` or `::` it becomes a plain identifier,
// so `x.delete()` never reaches this function).
std::shared_ptr<Statement> Parser::parseDelete() {
    const Token startToken = currentToken;

    eat(TokenTypes::Delete);

    // `delete[] p;` destroys every element of an array made by `new T[n]`
    bool isArray = false;
    if (currentToken.getType() == TokenTypes::LeftBracket &&
        lexer.peekToken(1).getType() == TokenTypes::RightBracket) {
        eat(TokenTypes::LeftBracket);
        eat(TokenTypes::RightBracket);
        isArray = true;
    }

    switch (currentToken.getType()) {
        case TokenTypes::Semicolon:
        case TokenTypes::Newline:
        case TokenTypes::RightBrace:
        case TokenTypes::EOI:
            SYNTAX_ERROR_AT_TOKEN_F("Expected an expression after 'delete', found '%s'",
                           getTokenTypeName(currentToken.getType()).c_str());
            return nullptr;
        default:
            break;
    }

    auto operand = parseExpression();
    if (!operand) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected an expression after 'delete', found '%s'",
                       getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    auto stmt = std::make_shared<DeleteStatement>(operand, isArray);
    stmt->setPosition(startToken, previousToken);
    return stmt;
}


// defer <statement>;   or   defer { ... }
// Runs when the enclosing scope exits (end of block, return, break, continue), last in first out.
std::shared_ptr<Statement> Parser::parseDefer() {
    const Token startToken = currentToken;

    eat(TokenTypes::Identifier);   // the contextual keyword `defer`

    std::shared_ptr<Statement> action;
    if (currentToken.getType() == TokenTypes::LeftBrace) {
        action = parseBlock();
    } else {
        action = parseStatement(false);   // the caller consumes the terminator
    }

    if (!action) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected a statement or block after 'defer', found '%s'",
                       getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    auto stmt = std::make_shared<DeferStatement>(action);
    stmt->setPosition(startToken, previousToken);
    return stmt;
}

// move(a) function f(params) => R { body }
// A nested function that captures enclosing locals normally keeps them BY REFERENCE (its environment lives in the
// creator's stack frame and cannot escape). `move(a)` copies the captured variables into arena `a` when the
// declaration runs, so the closure can be returned or handed on as long as `a` is alive. Only the contextual
// keyword is new: everything after `move(a)` is an ordinary function declaration.
std::shared_ptr<Statement> Parser::parseMoveFunction() {
    Token startToken = currentToken;
    eat(TokenTypes::Identifier);                       // the contextual keyword `move`
    eat(TokenTypes::LeftParen);
    const std::string arenaName = currentToken.getValue();
    eat(TokenTypes::Identifier, expectedIdentifierMessage("arena name"));
    eat(TokenTypes::RightParen);

    std::shared_ptr<Statement> stmt = parseFunctionDeclaration("", {});
    auto decl = std::dynamic_pointer_cast<FunctionDeclaration>(stmt);
    if (!decl) {
        console.reportError(Console::SYNTAX_ERROR, "Expected a function declaration after 'move(" + arenaName + ")'",
                            "To resolve this:\n1. Write: move(" + arenaName + ") function name(params) => R { ... }",
                            errorSpanAtCurrentToken());
        return nullptr;
    }
    decl->isMove = true;
    decl->moveArena = arenaName;
    return stmt;
}

// arena a { ... }
// Everything allocated from `a` (`new(a) T`, `Str.String(a)`) is released when the block exits: end of block,
// return, break and continue. Lowered to a block holding
//     let __arena_a: Arena;  let a: Arena* = &__arena_a;  defer __arena_a.destroy();  { body }
// The three lines are parsed by an ordinary Parser over that text, so they are exactly what the user could
// have written by hand, and the existing `defer` machinery does the rest.
std::shared_ptr<Statement> Parser::parseArena() {
    const Token startToken = currentToken;

    eat(TokenTypes::Identifier);                       // the contextual keyword `arena`
    const std::string name = currentToken.getValue();
    eat(TokenTypes::Identifier, expectedIdentifierMessage("arena name"));

    auto body = parseBlock();
    if (!body) {
        SYNTAX_ERROR_AT_TOKEN_F("Expected a block after 'arena %s', found '%s'",
                       name.c_str(), getTokenTypeName(currentToken.getType()).c_str());
        return nullptr;
    }

    const std::string hidden = "__arena_" + name;
    const std::string prologue =
        "let " + hidden + ": Arena;\n"
        "let " + name + ": Arena* = &" + hidden + ";\n"
        "defer " + hidden + ".destroy();\n";

    Lexer prologueLexer(prologue, startToken.getFilePath());
    Parser prologueParser(prologueLexer);
    std::vector<std::shared_ptr<Statement>> stmts;
    for (int guard = 0; guard < 32 && prologueParser.currentToken.getType() != TokenTypes::EOI; ++guard) {
        auto st = prologueParser.parseStatement();
        if (st) {
            st->setPosition(startToken, startToken);   // errors point at the `arena` keyword, not at the helper text
            stmts.push_back(st);
        }
    }
    if (stmts.size() != 3) {
        REPORT_ERROR_WITH_SPAN(
            Console::SYNTAX_ERROR,
            "Could not set up the arena '" + name + "' (is the Arena type available? import standard/1/Arena.os)",
            errorSpanAtCurrentToken()
        );
        return nullptr;
    }
    stmts.push_back(body);

    auto block = std::make_shared<BlockStatement>(stmts);
    if (auto bodyBlock = std::dynamic_pointer_cast<BlockStatement>(body)) block->isGlobal = bodyBlock->isGlobal;
    block->setPosition(startToken, previousToken);
    return block;
}

} // namespace Omniscript