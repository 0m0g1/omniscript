#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/SizeOfStatement.h>
#include <omniscript/Statements/OffsetOfStatement.h>

namespace Omniscript {

namespace {
// `List<T>{}` / `Mod.List<Mod.T>{}`: a zero-initialised value of a (generic) struct type.
// Equivalent to what `let x: List<T>;` produces: a NullExpression of the parsed type, so it goes
// through the same type resolution / generic instantiation as a declaration does.
class TypeDefaultValue : public TypedStatement, public NamedStatement {
public:
    std::shared_ptr<Statement> evaluate(SymbolTableType) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType) override {
        auto e = std::make_shared<NullExpression>(type);
        e->setSpan(getSpan());
        return e;
    }
    std::string toString() const override { return "TypeDefaultValue(" + (type ? type->toString() : std::string("?")) + ")"; }
    std::string formatError(const std::string& msg) const override { return "Error in '" + toString() + "'.\n" + msg; }
    std::shared_ptr<Statement> clone() const override {
        auto c = std::make_shared<TypeDefaultValue>();
        c->setType(getType());
        c->setRootType(getRootType());
        c->setSpan(getSpan());
        return c;
    }
};
} // namespace

// One-shot flag set by parseUnaryExpression for `*ident = value;` so that the identifier is
// parsed on its own and the assignment is applied to the dereference, not to the identifier.
bool g_deferAssignmentToUnary = false;

std::shared_ptr<Statement> Parser::parseIdentifier() {
    const bool deferAssignment = g_deferAssignmentToUnary;
    g_deferAssignmentToUnary = false;  // consume: must not leak into nested identifiers
    // Inline assembly. `asm` is a keyword only in these shapes, so a variable named asm still works:
    //   asm("text")  asm("text" : outputs : inputs : clobbers)  asm att("text" ...)  asm { code: "text"; ... }
    if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "asm") {
        const TokenTypes next = lexer.peekToken(1).getType();
        bool isAsm = false;
        if (next == TokenTypes::LeftParen && lexer.peekToken(2).getType() == TokenTypes::StringLiteral) {
            isAsm = true;
        } else if (next == TokenTypes::Identifier &&
                   (lexer.peekToken(1).getValue() == "att" || lexer.peekToken(1).getValue() == "intel") &&
                   lexer.peekToken(2).getType() == TokenTypes::LeftParen &&
                   lexer.peekToken(3).getType() == TokenTypes::StringLiteral) {
            isAsm = true;
        } else if (next == TokenTypes::LeftBrace) {
            int k = 2;
            while (lexer.peekToken(k).getType() == TokenTypes::Newline) ++k;
            const std::string w = lexer.peekToken(k).getValue();
            isAsm = (w == "code" || w == "in" || w == "out" || w == "clobber" || w == "dialect");
        }

        if (isAsm) {
            Token startToken = currentToken;
            eat(TokenTypes::Identifier);   // eat "asm"
            auto node = std::make_shared<AsmStatement>();
            auto skipNewlines = [&]() { while (currentToken.getType() == TokenTypes::Newline) eat(TokenTypes::Newline); };
            auto asmError = [&](const std::string& msg) {
                console.reportError(Console::SYNTAX_ERROR, msg,
                    "Inline asm forms:\n  asm(\"cli\");\n  asm(\"out dx, al\" : : \"{al}\"(v), \"{dx}\"(p));\n  asm { code: \"cli\"; in dx: p; clobber memory; }",
                    errorSpanAtCurrentToken());
            };

            if (currentToken.getType() == TokenTypes::LeftBrace) {
                // ---- structured block ----
                //   asm { code: "out dx, al"; in al: val; in dx: port; out al: u8; clobber memory; dialect: att; }
                eat(TokenTypes::LeftBrace);
                skipNewlines();
                bool haveCode = false;
                while (currentToken.getType() != TokenTypes::RightBrace && currentToken.getType() != TokenTypes::EOI) {
                    const std::string key = currentToken.getValue();
                    if (key == "code") {
                        eat(currentToken.getType());
                        eat(TokenTypes::Colon, "Expected ':' after 'code' in an asm block, e.g. code: \"cli\";");
                        node->text = currentToken.getValue();
                        eat(TokenTypes::StringLiteral, "The asm 'code' must be a string.");
                        haveCode = true;
                    } else if (key == "dialect") {
                        eat(currentToken.getType());
                        eat(TokenTypes::Colon, "Expected ':' after 'dialect', e.g. dialect: att;");
                        const std::string which = currentToken.getValue();
                        if (which != "att" && which != "intel") {
                            asmError("asm dialect must be 'att' or 'intel', found '" + which + "'");
                        }
                        node->attDialect = (which == "att");
                        eat(currentToken.getType());
                    } else if (key == "in" || key == "out") {
                        eat(currentToken.getType());
                        // register name (`dx`) -> "{dx}"; a string is taken as a raw constraint ("r", "i")
                        std::string constraint = currentToken.getValue();
                        if (currentToken.getType() != TokenTypes::StringLiteral) constraint = "{" + constraint + "}";
                        eat(currentToken.getType());
                        eat(TokenTypes::Colon, "Expected ':' after the register, e.g. in dx: port;  out al: u8;");
                        if (key == "in") {
                            node->inputs.push_back({constraint, parseExpression()});
                        } else {
                            auto outType = resolveType(parseType());
                            node->outputs.push_back({"=" + constraint, outType});
                        }
                    } else if (key == "clobber") {
                        eat(currentToken.getType());
                        while (true) {
                            node->clobbers.push_back(currentToken.getValue());
                            eat(currentToken.getType());
                            if (currentToken.getType() != TokenTypes::Comma) break;
                            eat(TokenTypes::Comma);
                        }
                    } else {
                        asmError("Unknown asm block entry '" + key + "' (expected code, in, out, clobber or dialect)");
                        eat(currentToken.getType());   // always advance
                    }
                    if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);
                    skipNewlines();
                }
                eat(TokenTypes::RightBrace);
                if (!haveCode) {
                    asmError("An asm block needs a code: \"...\"; entry");
                }
            } else {
                // ---- GCC-style: asm("text" : outputs : inputs : clobbers) ----
                if (currentToken.getType() == TokenTypes::Identifier) {   // asm att(...) / asm intel(...)
                    node->attDialect = (currentToken.getValue() == "att");
                    eat(TokenTypes::Identifier);
                }
                eat(TokenTypes::LeftParen);
                skipNewlines();
                node->text = currentToken.getValue();
                eat(TokenTypes::StringLiteral);
                skipNewlines();

                int section = 0;   // 0 = template only, 1 = outputs, 2 = inputs, 3 = clobbers
                while (currentToken.getType() == TokenTypes::Colon || currentToken.getType() == TokenTypes::ScopeResolution) {
                    section += (currentToken.getType() == TokenTypes::ScopeResolution) ? 2 : 1;   // `::` = an empty section
                    eat(currentToken.getType());
                    skipNewlines();
                    if (section > 3) {
                        asmError("asm has at most three ':' sections (outputs, inputs, clobbers)");
                        break;
                    }
                    while (currentToken.getType() == TokenTypes::StringLiteral) {
                        const std::string constraint = currentToken.getValue();
                        eat(TokenTypes::StringLiteral);
                        if (section == 3) {
                            node->clobbers.push_back(constraint);
                        } else {
                            eat(TokenTypes::LeftParen, section == 1
                                ? "An asm output is written \"={reg}\"(type), e.g. \"={al}\"(u8)."
                                : "An asm input is written \"{reg}\"(value), e.g. \"{dx}\"(port).");
                            if (section == 1) {
                                auto outType = resolveType(parseType());
                                node->outputs.push_back({constraint, outType});
                            } else {
                                node->inputs.push_back({constraint, parseExpression()});
                            }
                            eat(TokenTypes::RightParen);
                        }
                        skipNewlines();
                        if (currentToken.getType() != TokenTypes::Comma) break;
                        eat(TokenTypes::Comma);
                        skipNewlines();
                    }
                }
                eat(TokenTypes::RightParen);
            }

            if (node->outputs.size() > 1) {
                asmError("asm supports at most one output in this version");
            }
            auto resultType = (!node->outputs.empty() && node->outputs[0].type)
                                  ? node->outputs[0].type
                                  : Type::createPrimitiveType(Kind::Void);
            node->setType(resultType);
            node->setRootType(resultType);
            node->setPosition(startToken, currentToken);
            return node;
        }
    }

    // offsetof(Type, field)
    if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "offsetof") {
        Token startToken = currentToken;
        eat(TokenTypes::Identifier);   // eat "offsetof"
        eat(TokenTypes::LeftParen);
        std::vector<std::string> typeTokens = parseType();
        auto type = resolveType(typeTokens);
        eat(TokenTypes::Comma);
        const std::string field = currentToken.getValue();
        eat(TokenTypes::Identifier, "offsetof expects a field name after the comma, e.g. offsetof(Point, y).");
        eat(TokenTypes::RightParen);

        auto node = std::make_shared<OffsetOfStatement>();
        node->measuredType = type;
        node->fieldName = field;
        node->setType(Type::createPrimitiveType(Kind::Int32));
        node->setRootType(std::make_shared<Type>(Kind::Int8));
        node->setPosition(startToken, currentToken);
        return node;
    }

    // static_assert(condition) or static_assert(condition, "message")
    if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "static_assert") {
        Token startToken = currentToken;
        eat(TokenTypes::Identifier);   // eat "static_assert"
        eat(TokenTypes::LeftParen);
        auto node = std::make_shared<StaticAssertStatement>();
        node->condition = parseExpression();
        if (currentToken.getType() == TokenTypes::Comma) {
            eat(TokenTypes::Comma);
            node->message = currentToken.getValue();   // the message literal
            eat(currentToken.getType());
        }
        eat(TokenTypes::RightParen);
        node->setType(Type::createPrimitiveType(Kind::Void));
        node->setRootType(Type::createPrimitiveType(Kind::Void));
        node->setPosition(startToken, currentToken);
        return node;
    }

    if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "sizeof") {
        Token startToken = currentToken;
        eat(TokenTypes::Identifier); // eat "sizeof"
        eat(TokenTypes::LeftParen);
        
        // Parse the type inside the parentheses
        std::vector<std::string> typeTokens = parseType();
        auto type = resolveType(typeTokens);
        
        eat(TokenTypes::RightParen);
        
        // Defer measuring: Type::getSize() is 0 for structs and for an unsubstituted T.
        auto node = std::make_shared<SizeOfStatement>();
        node->measuredType = type;
        // The node evaluates to an integer: report the same types the old integer literal did, so
        // expressions like `n * sizeof(T)` type-check even when T is a struct.
        node->setType(Type::createPrimitiveType(Kind::Int32));
        node->setRootType(std::make_shared<Type>(Kind::Int8));
        node->setPosition(startToken, currentToken);
        return node;
    }

    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();

    // `x++` is lowered to an assignment only when it is a whole statement.
    const TokenTypes beforeId = previousToken.getType();
    const bool startsStatement = beforeId == TokenTypes::Newline || beforeId == TokenTypes::Semicolon ||
        beforeId == TokenTypes::LeftBrace || beforeId == TokenTypes::RightBrace ||
        beforeId == TokenTypes::RightParen || previousToken.getValue() == "else";
    std::string rootIdentifier = currentToken.getValue();
    DEBUG_LOG("The root identifier is '" + rootIdentifier + "'.");
    eat(TokenTypes::Identifier, [&]() {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Provide a valid identifier\n"
            "2. Check identifier syntax\n"
            "3. Expected token: identifier, found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected identifier, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
    });
    
    // `<` Type (',' Type)* `>` immediately followed by `.` or `::`  ->  member access on a generic
    // type, e.g. `L.List<int>.new()`. Scans only type-ish tokens, so `a < b > .5` style
    // comparisons never match.
    auto isGenericTypeThenMember = [&]() -> bool {
        if (currentToken.getType() != TokenTypes::LessThan) return false;
        int depth = 1;
        int i = 1;
        while (depth > 0) {
            switch (lexer.peekToken(i).getType()) {
                case TokenTypes::Identifier:
                case TokenTypes::Dot:
                case TokenTypes::Comma:
                case TokenTypes::Multiply:
                case TokenTypes::Power:
                case TokenTypes::QuestionMark:
                case TokenTypes::BitwiseAnd:
                    break;
                case TokenTypes::LessThan:    depth++;    break;
                case TokenTypes::GreaterThan: depth--;    break;
                case TokenTypes::ShiftRight:  depth -= 2; break;
                default: return false;
            }
            i++;
        }
        const TokenTypes after = lexer.peekToken(i).getType();
        // `List<int>{ x: 1 }` (non-empty braces) is a generic struct literal with field initialisers:
        // specialise the name here so the ordinary `Type { ... }` constructor path below handles it.
        // `List<int>{}` keeps its dedicated zero-initialising path (TypeDefaultValue).
        const bool fieldLiteral = after == TokenTypes::LeftBrace &&
                                  lexer.peekToken(i + 1).getType() != TokenTypes::RightBrace;
        return depth == 0 && (after == TokenTypes::Dot || after == TokenTypes::ScopeResolution || fieldLiteral);
    };

    // If `name` is followed by `<T...>` and then `.member`, consume the type arguments and rewrite
    // `name` to its specialised form (`List` + <int> -> `List_i32`), exactly as generic calls do.
    auto specializeIfGenericType = [&](std::string& name) {
        if (!isGenericTypeThenMember()) return;
        std::vector<std::string> typeParams = parseTypeParametersForCall();
        if (typeParams.empty()) {
            console.reportError(Console::SYNTAX_ERROR, "Invalid generic type parameters",
                "To resolve this:\n1. Verify generic type syntax\n2. Ensure valid type identifiers",
                errorSpanAtCurrentToken());
            return;
        }
        name = generateSpecializedNameForCall(name, typeParams);
        DEBUG_LOG("Specialized generic type to: " + name);
    };

    specializeIfGenericType(rootIdentifier);   // `List<int>.new()` with no namespace prefix
    std::shared_ptr<Statement> expr = std::make_shared<GetVariable>(rootIdentifier);
    expr->setPosition(startToken, currentToken);

    std::vector<std::string> accessContext = { rootIdentifier };
    std::string currentMember = rootIdentifier;

    // `super.x` is `this.__base.x`: the embedded base of this class. A method called through it is called directly,
    // never through the vtable (see MemberAccess::express), so an override can call the version it replaces.
    if (rootIdentifier == "super" && currentToken.getType() == TokenTypes::Dot) {
        auto self = std::make_shared<GetVariable>("this");
        self->setPosition(startToken, currentToken);
        auto base = std::make_shared<MemberAccess>(std::static_pointer_cast<Statement>(self), "__base");
        base->setPosition(startToken, currentToken);
        base->setSpan(span);
        base->setAccessContext({ "this" });
        expr = base;
        accessContext = { "this", "__base" };
        currentMember = "__base";
    }

    // `<` Type (',' Type)* `>` immediately followed by `{`  ->  generic struct literal.
    // Scans only type-ish tokens, so comparisons like `a < b` never match.
    auto isGenericBraceLiteral = [&]() -> bool {
        if (currentToken.getType() != TokenTypes::LessThan) return false;
        int depth = 1;
        int i = 1;
        while (depth > 0) {
            switch (lexer.peekToken(i).getType()) {
                case TokenTypes::Identifier:
                case TokenTypes::Dot:
                case TokenTypes::Comma:
                case TokenTypes::Multiply:
                case TokenTypes::Power:
                case TokenTypes::QuestionMark:
                case TokenTypes::BitwiseAnd:
                    break;
                case TokenTypes::LessThan:   depth++;    break;
                case TokenTypes::GreaterThan: depth--;   break;
                case TokenTypes::ShiftRight: depth -= 2; break;
                default: return false;
            }
            i++;
        }
        return depth == 0 && lexer.peekToken(i).getType() == TokenTypes::LeftBrace;
    };
    
    while (true) {
        Token currentStartToken = currentToken;
        
        if (currentToken.getType() == TokenTypes::LeftParen) {
            // Function/method call
            std::vector<std::shared_ptr<Statement>> args = parseArguments();
            // if (args.empty() && currentToken.getType() != TokenTypes::RightParen) {
            //     console.reportError(
            //         Console::SYNTAX_ERROR,
            //         "Failed to parse function call arguments",
            //         "To resolve this:\n1. Verify argument syntax\n2. Check for valid expressions\n3. Ensure proper parentheses",
            //         span
            //     );
            //     return expr;
            // }
            
            // If the current expression is a MemberAccess, mark it as a call and set arguments
            if (auto memberAccess = std::dynamic_pointer_cast<MemberAccess>(expr)) {
                memberAccess->setArguments(args);
                memberAccess->setPosition(currentStartToken, previousToken);
                memberAccess->setSpan(span);
                DEBUG_LOG("Marked MemberAccess as call: " + memberAccess->toString());
                continue;
            }
            
            // For other expressions, create Call with proper context
            auto call = std::make_shared<Call>(expr, currentMember, args);
            call->setPosition(currentStartToken, previousToken);

            
            // Set access context (excluding the current member being called)
            std::vector<std::string> callContext = accessContext;
            if (!callContext.empty()) {
                callContext.pop_back();
            }
            call->setAccessContext(callContext);
            
            std::string contextStr = "empty";
            if (!callContext.empty()) {
                contextStr = "";
                for (size_t i = 0; i < callContext.size(); ++i) {
                    if (i > 0) contextStr += ".";
                    contextStr += callContext[i];
                }
            }
            
            DEBUG_LOG("Created call to '" + currentMember + "' with context: " + contextStr);
            
            expr = call;
            continue;
        }
        
        else if (currentToken.getType() == TokenTypes::LeftBrace) {
            // Constructor call
            std::vector<std::shared_ptr<Statement>> args = parseArguments(
                TokenTypes::LeftBrace, TokenTypes::RightBrace, TokenTypes::Colon);
            // 'Type{}' is valid: parseArguments() consumed both braces and returned an
            // empty list, so the token just before the current one is the closing '}'.
            // Only report an error when no closing brace was consumed.
            if (args.empty() &&
                previousToken.getType() != TokenTypes::RightBrace &&
                currentToken.getType() != TokenTypes::RightBrace) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Failed to parse constructor call arguments",
                    "To resolve this:\n1. Verify argument syntax\n2. Check for valid expressions\n3. Ensure proper braces",
                    span
                );
                return expr;
            }
            
            // Use the full dotted name (`Str.String`): the struct and its callable are registered
            // under the qualified name, so the bare last component (`String`) isn't callable.
            std::string constructedType;
            for (size_t k = 0; k < accessContext.size(); ++k) {
                if (k > 0) constructedType += ".";
                constructedType += accessContext[k];
            }
            auto constructor = std::make_shared<ObjectConstructorStatement>(expr, constructedType, "", args);
            constructor->setPosition(currentStartToken, previousToken);
            constructor->setSpan(span);
            
            // Set access context for constructor
            std::vector<std::string> constructorContext = accessContext;
            if (!constructorContext.empty()) {
                constructorContext.pop_back();
            }
            
            if (auto ctxAware = std::dynamic_pointer_cast<ContextAwareStatement>(constructor)) {
                ctxAware->setAccessContext(constructorContext);
            }
            
            expr = constructor;
            continue;
        }
        
        else if (currentToken.getType() == TokenTypes::Dot || 
                 currentToken.getType() == TokenTypes::ScopeResolution) {
            // Member access
            TokenTypes op = currentToken.getType();
            eat(currentToken.getType(), [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Use '.' or '::' for member access\n"
                    "2. Check member access syntax\n"
                    "3. Expected token: '.' or '::', found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Expected '.' or '::' for member access, found '%s'", 
                        getTokenTypeName(currentToken.getType()).c_str()),
                    suggestion,
                    span
                );
            });
            std::string nextMember = currentToken.getValue();
            eat(TokenTypes::Identifier, [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Provide a valid member name after '.' or '::'\n"
                    "2. Check member access syntax\n"
                    "3. Expected token: identifier, found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    expectedIdentifierMessage("member name"),
                    suggestion,
                    errorSpanAtCurrentToken()
                );
            });
            specializeIfGenericType(nextMember);   // `L.List<int>.new()` -> member `List_i32`
            
            auto memberAccess = std::make_shared<MemberAccess>(expr, nextMember);
            memberAccess->setPosition(currentStartToken, previousToken);
            memberAccess->setSpan(span);
            
            // Update access context
            accessContext.push_back(nextMember);
            currentMember = nextMember;
            
            // Set access context (excluding the current member)
            std::vector<std::string> memberContext = accessContext;
            if (!memberContext.empty()) {
                memberContext.pop_back();
            }
            memberAccess->setAccessContext(memberContext);
            
            std::string contextStr = "empty";
            if (!memberContext.empty()) {
                contextStr = "";
                for (size_t i = 0; i < memberContext.size(); ++i) {
                    if (i > 0) contextStr += ".";
                    contextStr += memberContext[i];
                }
            }
            
            DEBUG_LOG("Created member access to '" + nextMember + "' with context: " + contextStr);
            
            expr = memberAccess;
            continue;
        }
        
        else if (currentToken.getType() == TokenTypes::Arrow && !inMatchPattern_) {
            // Arrow access (pointer dereference). Not inside a match pattern: there '=>' ends the pattern.
            eat(TokenTypes::Arrow, [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Use '->' for pointer member access\n"
                    "2. Check arrow access syntax\n"
                    "3. Expected token: '->', found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Expected '->' for pointer member access, found '%s'", 
                        getTokenTypeName(currentToken.getType()).c_str()),
                    suggestion,
                    span
                );
            });
            std::string nextMember = currentToken.getValue();
            eat(TokenTypes::Identifier, [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Provide a valid member name after '->'\n"
                    "2. Check arrow access syntax\n"
                    "3. Expected token: identifier, found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    expectedIdentifierMessage("member name"),
                    suggestion,
                    errorSpanAtCurrentToken()
                );
            });
            
            auto arrowAccess = std::make_shared<ArrowAccess>(expr, nextMember);
            arrowAccess->setPosition(currentStartToken, previousToken);
            arrowAccess->setSpan(span);
            
            // Update context
            accessContext.push_back(nextMember);
            currentMember = nextMember;
            
            // Set access context
            std::vector<std::string> arrowContext = accessContext;
            if (!arrowContext.empty()) {
                arrowContext.pop_back();
            }
            arrowAccess->setAccessContext(arrowContext);
            
            expr = arrowAccess;
            continue;
        }
        
        else if (currentToken.getType() == TokenTypes::LeftBracket) {
            // Array/index access
            eat(TokenTypes::LeftBracket, [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Start index access with '['\n"
                    "2. Check array access syntax\n"
                    "3. Expected token: '[', found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Expected '[' for index access, found '%s'", 
                        getTokenTypeName(currentToken.getType()).c_str()),
                    suggestion,
                    span
                );
            });
            auto index = parseExpression();
            if (!index) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Invalid index expression",
                    "To resolve this:\n1. Provide a valid index expression\n2. Check expression syntax\n3. Ensure valid literals or identifiers",
                    span
                );
                return expr;
            }
            eat(TokenTypes::RightBracket, [&]() {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Close index access with ']'\n"
                    "2. Check for matching brackets\n"
                    "3. Expected token: ']', found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Expected ']' to close index access, found '%s'", 
                        getTokenTypeName(currentToken.getType()).c_str()),
                    suggestion,
                    span
                );
            });
            expr = std::make_shared<IndexAccess>(expr, index);
            expr->setPosition(currentStartToken, previousToken);
            expr->setSpan(span);
            continue;
        }
        
        else if (isGenericBraceLiteral()) {
            // Rebuild the full type tokens (`L . List < Str . String >`) exactly as parseType would
            // have produced them, then resolve like a declared type.
            std::vector<std::string> typeTokens;
            for (size_t k = 0; k < accessContext.size(); ++k) {
                if (k > 0) typeTokens.push_back(".");
                typeTokens.push_back(accessContext[k]);
            }
            eat(TokenTypes::LessThan);
            typeTokens.push_back("<");
            while (true) {
                std::vector<std::string> arg = parseType();
                if (arg.empty()) return expr;
                typeTokens.insert(typeTokens.end(), arg.begin(), arg.end());
                if (currentToken.getType() == TokenTypes::Comma) {
                    eat(TokenTypes::Comma);
                    typeTokens.push_back(",");
                    continue;
                }
                break;
            }
            // `List<List<i32>>`: the inner parseType already consumed the `>>` token.
            if (previousToken.getType() != TokenTypes::ShiftRight) {
                eat(TokenTypes::GreaterThan, "Expected '>' to close generic type arguments.");
            }
            typeTokens.push_back(">");

            std::vector<std::shared_ptr<Statement>> fieldArgs = parseArguments(
                TokenTypes::LeftBrace, TokenTypes::RightBrace, TokenTypes::Colon);
            if (!fieldArgs.empty()) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Field initialisers are not supported in generic struct literals yet",
                    "To resolve this:\n1. Use `Type<...>{}` and assign the fields afterwards",
                    span
                );
                return expr;
            }

            auto literal = std::make_shared<TypeDefaultValue>();
            auto resolved = resolveType(typeTokens);
            literal->setType(resolved);
            literal->setRootType(resolved);
            literal->setPosition(currentStartToken, previousToken);
            literal->setSpan(span);
            expr = literal;
            continue;
        }

        else if (isGenericCallOrConstructor()) {
            // Generic function call
            std::vector<std::string> typeParams = parseTypeParametersForCall();
            if (typeParams.empty()) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Invalid generic type parameters",
                    "To resolve this:\n1. Verify generic type syntax\n2. Ensure valid type identifiers\n3. Check type parameter syntax",
                    span
                );
                return expr;
            }
            std::string specializedName = generateSpecializedNameForCall(currentMember, typeParams);
            DEBUG_LOG("Generated Specialized Name: " + specializedName);
            
            std::vector<std::shared_ptr<Statement>> args = parseArguments();
            // 'f<T>()' is valid: parseArguments() consumed the closing ')' and returned an
            // empty list, so only report an error when no closing parenthesis was consumed.
            if (args.empty() &&
                previousToken.getType() != TokenTypes::RightParen &&
                currentToken.getType() != TokenTypes::RightParen) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Failed to parse generic call arguments",
                    "To resolve this:\n1. Verify argument syntax\n2. Check for valid expressions\n3. Ensure proper parentheses",
                    span
                );
                return expr;
            }
            
            auto genericCall = std::make_shared<Call>(expr, specializedName, args);
            genericCall->setPosition(currentStartToken, previousToken);
            genericCall->setSpan(span);
            
            // Set access context
            std::vector<std::string> genericContext = accessContext;
            if (!genericContext.empty()) {
                genericContext.pop_back();
            }
            genericCall->setAccessContext(genericContext);
            
            expr = genericCall;
            continue;
        }
        
        else if (!deferAssignment && isAssignmentExpression(currentToken.getType()) &&
                 ((currentToken.getType() != TokenTypes::Increment && currentToken.getType() != TokenTypes::Decrement) ||
                  (startsStatement && (lexer.peekToken(1).getType() == TokenTypes::Semicolon ||
                                       lexer.peekToken(1).getType() == TokenTypes::Newline ||
                                       lexer.peekToken(1).getType() == TokenTypes::RightBrace ||
                                       lexer.peekToken(1).getType() == TokenTypes::RightParen ||
                                       lexer.peekToken(1).getType() == TokenTypes::EOI)))) {
            // Assignment
            expr = parseAssignment(expr);
            if (!expr) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Invalid assignment expression",
                    "To resolve this:\n1. Verify assignment syntax\n2. Check for valid right-hand side expression\n3. Ensure proper operator usage",
                    span
                );
                return expr;
            }
            expr->setPosition(currentStartToken, previousToken);
            expr->setSpan(span);
            break;
        }
        
        else {
            // End of chain
            break;
        }
    }
    
    // Set final access context for the entire expression
    if (auto ctxAware = std::dynamic_pointer_cast<ContextAwareStatement>(expr)) {
        std::vector<std::string> finalContext = accessContext;
        if ((std::dynamic_pointer_cast<Call>(expr) || std::dynamic_pointer_cast<MemberAccess>(expr)) && !finalContext.empty()) {
            finalContext.pop_back();
        }
        ctxAware->setAccessContext(finalContext);
        DEBUG_LOG("Final identifier access context: " + ctxAware->getContextAsString());
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();
    expr->setPosition(startToken, currentToken);
    
    return expr;
}

} // namespace Omniscript