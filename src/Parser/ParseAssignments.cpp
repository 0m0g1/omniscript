#include <cctype>
#include <cstdint>
#include <string>
#include <variant>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Semantic/VariableAttributes.h>
#include <omniscript/omniscript_pch.h>

namespace Omniscript { extern bool g_errorAlreadyReported; }   // defined in Parser.cpp

#include <cstdio>
#include <cstdlib>

namespace Omniscript {

extern std::shared_ptr<FunctionType> g_lambdaExprHint;   // defined in ParseFunctions.cpp
extern bool g_lambdaExprForm;
extern bool g_lambdaExprBuilt;

// Defined in AssignmentsAndGetterStatements.cpp: records where a variable is declared so a use that comes
// before the declaration can be reported as "declare it first" instead of "not declared".
void noteVariableDeclaration(const std::string& name, const FileSpan& at);

// The lexer stores integer literals in the token's variant value, not as text (getValue() is empty for
// them), the same way ParseTypes.cpp reads array sizes. Returns the number as text, or the token text.
static std::string integerTokenText(const Token& tok) {
    if (auto v = std::get_if<int64_t>(&tok.getVariantValue())) {
        return std::to_string(*v);
    }
    return tok.getValue();
}

// `a <op>= b` is lowered to `a = a <op> b`; the flag lets the semantic phase call `can <op>=` instead.
static std::shared_ptr<Statement> makeCompoundBinary(std::shared_ptr<Statement> lhs, TokenTypes op, std::shared_ptr<Statement> rhs) {
    auto bin = std::make_shared<ASTBinaryExpression>(lhs, op, rhs);
    bin->fromCompound = true;
    if (lhs) bin->setSpan(lhs->getSpan());   // without a span the `safe` region test cannot see `p += 1`
    return bin;
}


bool Parser::isAssignmentExpression(TokenTypes tokenType) {
    if (tokenType == TokenTypes::Assign || 
        tokenType == TokenTypes::PlusAssign || 
        tokenType == TokenTypes::MinusAssign || 
        tokenType == TokenTypes::DivideAssign || 
        tokenType == TokenTypes::MultiplyAssign || 
        tokenType == TokenTypes::Increment || 
        tokenType == TokenTypes::Decrement ||
        tokenType == TokenTypes::BitwiseXorAssign ||
        tokenType == TokenTypes::BitwiseAndAssign ||
        tokenType == TokenTypes::BitwiseOrAssign ||
        tokenType == TokenTypes::ShiftLeftAssign ||
        tokenType == TokenTypes::ShiftRightAssign  
    ) {
        return true;
    }
    return false;
}

std::shared_ptr<Statement> Parser::parseAssignment(parameterType paramTypes) {
    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();

    TokenTypes variableType = TokenTypes::Let;
    std::string variableName;
    std::shared_ptr<Type> type = nullptr;

    if (currentToken.getType() == TokenTypes::Let) {
        eat(TokenTypes::Let);
        variableType = TokenTypes::Let;
    } else if (currentToken.getType() == TokenTypes::Const) {
        eat(TokenTypes::Const);
        variableType = TokenTypes::Const;
    } else {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Use 'let' or 'const' for variable declaration\n"
            "2. Check for correct syntax\n"
            "3. Expected token: 'let' or 'const', found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected 'let' or 'const' for variable declaration, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
        return nullptr;
    }

    if (currentToken.getType() != TokenTypes::Identifier) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Provide a valid identifier name\n"
            "2. Check for correct variable naming syntax\n"
            "3. Expected token: Identifier, found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            expectedIdentifierMessage("variable name"),
            suggestion,
            errorSpanAtCurrentToken()
        );
        return nullptr;
    }
    variableName = currentToken.getValue();
    noteVariableDeclaration(variableName, FileSpan(currentToken.getLine(), currentToken.getColumn(),
                                                   currentToken.getLine(), currentToken.getColumn(), currentToken.getFilePath()));
    eat(TokenTypes::Identifier);

    if (currentToken.getType() == TokenTypes::Colon) {
        eat(TokenTypes::Colon);
        std::vector<std::string> dataTypes = parseType();
        type = resolveType(dataTypes);
        if (!type) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Verify type name is defined\n"
                                   "2. Check for correct type spelling\n"
                                   "3. Ensure type is imported or in scope";
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Invalid type specification for variable '%s'", 
                    variableName.c_str()),
                suggestion,
                span
            );
            return nullptr;
        }
    }

    // `let x: T align(N)`: requested alignment in bytes (a power of two), recorded by name for the code generator.
    auto parseAlignClause = [&]() -> bool {
        if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "align") return true;
        eat(TokenTypes::Identifier);
        eat(TokenTypes::LeftParen);
        unsigned long long alignBytes = 0;
        // Read the number from the token text, whatever the lexer calls its type.
        const std::string alignText = integerTokenText(currentToken);
        {
            size_t used = 0;
            try { alignBytes = std::stoull(alignText, &used, 0); if (used != alignText.size()) alignBytes = 0; }
            catch (...) { alignBytes = 0; }
        }
        if (alignBytes != 0) eat(currentToken.getType());   // consume the number token
        eat(TokenTypes::RightParen);
        if (alignBytes == 0 || (alignBytes & (alignBytes - 1)) != 0 || alignBytes > 65536) {
            console.reportError(
                Console::SYNTAX_ERROR,
                "align(N) needs a power of two between 1 and 65536 for variable '" + variableName + "' (got '" + alignText + "')",
                "To resolve this:\nWrite the alignment in bytes, e.g. `let table: u64[512] align(4096);`",
                span);
            return false;
        }
        variableAlignmentRegistry()[variableName] = static_cast<unsigned>(alignBytes);
        return true;
    };
    if (!parseAlignClause()) { g_errorAlreadyReported = true; return nullptr; }

    if (currentToken.getType() != TokenTypes::Assign) {
        if (type) {
            // `let x: T;` -- declaration without an initializer: default-initialize.
            span.end.line = previousToken.getLine();
            span.end.col = previousToken.getColumn();
            span.end.filePath = previousToken.getFilePath();

            auto decl = std::make_shared<AssignVariable>(variableName, type, std::make_shared<Null>(type));
            if (variableType == TokenTypes::Const) {
                decl->markAsConstant();
            }
            decl->setPosition(startToken, currentToken);
            decl->setSpan(span);
            return decl;
        }
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Use '=' for assignment\n"
            "2. Check for correct assignment syntax\n"
            "3. Expected token: '=', found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected '=' for assignment, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
        return nullptr;
    }
    eat(TokenTypes::Assign);

    std::shared_ptr<Statement> lambda = parseLambdaFunction(variableName, paramTypes);
    if (!lambda) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify lambda function syntax\n"
            "2. Check for valid expression\n"
            "3. Ensure parameters match expected types for '%s'",
            variableName.c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Failed to parse lambda function for variable '%s'", 
                variableName.c_str()),
            suggestion,
            span
        );
        return nullptr;
    }

    if (auto funcDecl = std::dynamic_pointer_cast<FunctionDeclaration>(lambda)) {
        if (auto named = std::dynamic_pointer_cast<NamedStatement>(funcDecl)) {
            named->setName(variableName);
        }
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    if (variableType == TokenTypes::Const) {
        auto constant = std::make_shared<AssignVariable>(variableName, type, lambda);
        constant->markAsConstant();
        constant->setPosition(startToken, currentToken);
        constant->setSpan(span);
        return constant;
    }

    auto assign = std::make_shared<AssignVariable>(variableName, type, lambda);
    assign->setPosition(startToken, currentToken);
    assign->setSpan(span);
    return assign;
}

std::shared_ptr<Statement> Parser::parseAssignment(std::shared_ptr<Statement> assignee) {
    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();

    TokenTypes variableType = TokenTypes::Let;
    std::string variableName;
    std::shared_ptr<Statement> value;
    std::shared_ptr<Type> type;
    bool isReference = false;
    bool isPointer = false;
    bool isArray = false;
    
    std::vector<std::shared_ptr<Statement>> declarations;
    
    if (!assignee) {
        if (currentToken.getType() == TokenTypes::Let) {
            eat(TokenTypes::Let);
            variableType = TokenTypes::Let;
        } else if (currentToken.getType() == TokenTypes::Const) {
            eat(TokenTypes::Const);
            variableType = TokenTypes::Const;
        } else {
            variableName = previousToken.getValue();
        }

        do {
            if (currentToken.getType() != TokenTypes::Identifier) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Provide a valid identifier name\n"
                    "2. Check for correct variable naming syntax\n"
                    "3. Expected token: Identifier, found '%s'",
                    getTokenTypeName(currentToken.getType()).c_str()
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    expectedIdentifierMessage("variable name"),
                    suggestion,
                    errorSpanAtCurrentToken()
                );
                return nullptr;
            }
            variableName = currentToken.getValue();
            if (startToken.getType() == TokenTypes::Let || startToken.getType() == TokenTypes::Const) {
                noteVariableDeclaration(variableName, FileSpan(currentToken.getLine(), currentToken.getColumn(),
                                                               currentToken.getLine(), currentToken.getColumn(), currentToken.getFilePath()));
            }
            eat(TokenTypes::Identifier);

            std::vector<std::string> dataTypes;
            bool volatileVar = false;   // `let x: volatile T` on a non-pointer type: the variable's own loads/stores are volatile
            std::shared_ptr<Type> currentType = nullptr;
            std::shared_ptr<Statement> currentValue = nullptr;

            if (currentToken.getType() == TokenTypes::Colon) {
                eat(TokenTypes::Colon);
                dataTypes = parseType();
                // `volatile u32*` keeps the qualifier in the type (pointee is volatile). On anything else
                // (`volatile u32`, `volatile u32[4]`) it qualifies the variable itself: drop it from the type
                // and mark the variable volatile.
                if (dataTypes.size() > 1 && dataTypes[0] == "volatile") {
                    std::vector<std::string> unqualified(dataTypes.begin() + 1, dataTypes.end());
                    auto probe = resolveType(unqualified);
                    if (probe && !probe->isInvalid() && !std::dynamic_pointer_cast<PointerType>(probe)) {
                        dataTypes = unqualified;
                        volatileVar = true;
                    }
                }
                currentType = resolveType(dataTypes);
                if (!currentType) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify type '%s' is defined\n"
                        "2. Check for correct type spelling\n"
                        "3. Ensure type is imported or in scope",
                        join(dataTypes, ".").c_str()
                    );
                    console.reportError(
                        Console::SEMANTIC_ERROR,
                        Console::formatString("Invalid type specification for variable '%s'", 
                            variableName.c_str()),
                        suggestion,
                        span
                    );
                    return nullptr;
                }
                
                DEBUG_LOG("Parsing assignment for " + getTokenTypeName(variableType) + " '" + variableName + "' with type '" + currentType->toString() + "'.");

                // `let x: T align(N)`: requested alignment in bytes (a power of two), recorded by name for the code generator.
                auto parseAlignClause = [&]() -> bool {
                    if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "align") return true;
                    eat(TokenTypes::Identifier);
                    eat(TokenTypes::LeftParen);
                    unsigned long long alignBytes = 0;
                    // Read the number from the token text, whatever the lexer calls its type.
                    const std::string alignText = integerTokenText(currentToken);
                    {
                        size_t used = 0;
                        try { alignBytes = std::stoull(alignText, &used, 0); if (used != alignText.size()) alignBytes = 0; }
                        catch (...) { alignBytes = 0; }
                    }
                    if (alignBytes != 0) eat(currentToken.getType());   // consume the number token
                    eat(TokenTypes::RightParen);
                    if (alignBytes == 0 || (alignBytes & (alignBytes - 1)) != 0 || alignBytes > 65536) {
                        console.reportError(
                            Console::SYNTAX_ERROR,
                            "align(N) needs a power of two between 1 and 65536 for variable '" + variableName + "' (got '" + alignText + "')",
                            "To resolve this:\nWrite the alignment in bytes, e.g. `let table: u64[512] align(4096);`",
                            span);
                        return false;
                    }
                    variableAlignmentRegistry()[variableName] = static_cast<unsigned>(alignBytes);
                    return true;
                };
                if (!parseAlignClause()) { g_errorAlreadyReported = true; return nullptr; }

                // `let s: T(args);` is the same as `let s = T(args);` (C++ style declaration with a constructor call).
                if (currentToken.getType() == TokenTypes::LeftParen) {
                    std::string ctorName;
                    bool generic = false;
                    for (const auto& tk : dataTypes) {
                        if (tk == "<") generic = true;
                        if (tk.empty() || !(std::isalpha(static_cast<unsigned char>(tk[0])) || tk[0] == '_')) continue;
                        if (!ctorName.empty()) ctorName += ".";
                        ctorName += tk;
                    }
                    if (generic || ctorName.empty()) {
                        console.reportError(
                            Console::SYNTAX_ERROR,
                            "'let " + variableName + ": T(args);' needs a plain type name",
                            "To resolve this:\nUse 'let " + variableName + " = T<...>(args);' for generic types",
                            errorSpanAtCurrentToken()
                        );
                        return nullptr;
                    }
                    std::vector<std::shared_ptr<Statement>> ctorArgs = parseArguments();
                    auto ctorCall = std::make_shared<Call>(ctorName, ctorArgs);
                    ctorCall->setInstanceName(variableName);
                    ctorCall->isFromAssignment = true;
                    if (variableType == TokenTypes::Const) ctorCall->markAsConstant();
                    ctorCall->setPosition(startToken, currentToken);
                    declarations.push_back(ctorCall);
                    if (currentToken.getType() == TokenTypes::Comma) {
                        eat(TokenTypes::Comma);
                        continue;
                    }
                    break;
                }

                if (currentToken.getType() == TokenTypes::Assign) {
                    eat(TokenTypes::Assign);
                    // Declared function/closure type: lets `(x: int) => x + 1` take its return type from it.
                    {
                        std::shared_ptr<Type> hintType = currentType;
                        for (int depth = 0; hintType && depth < 4 && !std::dynamic_pointer_cast<FunctionType>(hintType); ++depth)
                            hintType = hintType->getPointeeType();
                        g_lambdaExprHint = std::dynamic_pointer_cast<FunctionType>(hintType);
                    }
                    currentValue = parseExpression();
                    g_lambdaExprHint = nullptr;
                    g_lambdaExprForm = false;
                    const bool exprLambdaBuilt = g_lambdaExprBuilt;
                    g_lambdaExprBuilt = false;
                    if (!currentValue) {
                        std::string suggestion = Console::formatString(
                            "To resolve this:\n"
                            "1. Provide a valid expression\n"
                            "2. Check for correct syntax\n"
                            "3. Ensure expression is compatible with type '%s'",
                            currentType->toString().c_str()
                        );
                        console.reportError(
                            Console::SYNTAX_ERROR,
                            Console::formatString("Failed to parse expression for variable '%s'", 
                                variableName.c_str()),
                            suggestion,
                            span
                        );
                        return nullptr;
                    }
                    // A lambda initializer keeps its own types: stamping the declared function type on it would retype the
                    // expressions inside its body.
                    if (!exprLambdaBuilt && !std::dynamic_pointer_cast<FunctionDeclaration>(currentValue))
                    if (auto typed = std::dynamic_pointer_cast<TypedStatement>(currentValue)) {
                        typed->setType(currentType);
                        typed->setRootType(currentType);
                    }
                } else {
                    // `let x: T;` -- C-style declaration without an initializer
                    // (function pointers, FFI out-params, buffers). Default-initialized.
                    currentValue = std::make_shared<Null>(currentType);
                }
            } else if (currentToken.getType() == TokenTypes::Assign) {
                eat(TokenTypes::Assign);
                std::string typeName = currentToken.getValue();
        
                std::shared_ptr<Statement> result = parseExpression();
                if (!result) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Provide a valid expression\n"
                        "2. Check for correct syntax\n"
                        "3. Ensure expression is valid for variable '%s'",
                        variableName.c_str()
                    );
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        Console::formatString("Failed to parse expression for variable '%s'", 
                            variableName.c_str()),
                        suggestion,
                        span
                    );
                    return nullptr;
                }
        
                if (auto objConstructor = std::dynamic_pointer_cast<ObjectConstructorStatement>(result)) {
                    objConstructor->setInstanceName(variableName);
                    objConstructor->setPosition(startToken, currentToken);
                    declarations.push_back(objConstructor);
                } else if (auto call = std::dynamic_pointer_cast<Call>(result)) {
                    call->setInstanceName(variableName);
                    call->isFromAssignment = true;
                    if (variableType == TokenTypes::Const) {
                        call->markAsConstant();
                    }
                    call->setPosition(startToken, currentToken);
                    declarations.push_back(call);
                } else if (auto funcDecl = std::dynamic_pointer_cast<FunctionDeclaration>(result)) {
                    if (auto named = std::dynamic_pointer_cast<NamedStatement>(funcDecl)) {
                        named->setName(variableName);
                    }
                    funcDecl->setPosition(startToken, currentToken);
                    declarations.push_back(funcDecl);
                } else {
                    currentValue = result;
                }
            } else {
                if (currentType && !currentType->isNullable()) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Provide an explicit value for non-nullable type '%s'\n"
                        "2. Use '=' followed by a valid expression\n"
                        "3. Consider using a nullable type if no initial value is intended",
                        currentType ? currentType->toString().c_str() : "unknown"
                    );
                    console.reportError(
                        Console::SEMANTIC_ERROR,
                        Console::formatString("Non-nullable type '%s' for variable '%s' requires an explicit value", 
                            currentType ? currentType->toString().c_str() : "unknown", variableName.c_str()),
                        suggestion,
                        span
                    );
                    return nullptr;
                }
                currentValue = std::make_shared<Null>(nullptr);
            }
            
            // `let c: closure(T) => R = <lambda>;` is declared as a named local function plus
            // `let c: closure(T) => R = <that name>;`, the same shape as `let c: closure(T) => R = addk;`.
            if (auto closureType = std::dynamic_pointer_cast<FunctionType>(currentType); closureType && closureType->isClosure) {
                if (auto lambdaDecl = std::dynamic_pointer_cast<FunctionDeclaration>(currentValue)) {
                    if (auto namedLambda = std::dynamic_pointer_cast<NamedStatement>(lambdaDecl)) {
                        const std::string lambdaName = "__lambda_" + variableName;
                        namedLambda->setName(lambdaName);
                        lambdaDecl->setPosition(startToken, currentToken);
                        declarations.push_back(lambdaDecl);
                        currentValue = std::make_shared<GetVariable>(lambdaName);
                    }
                }
            }

            if (currentValue) {
                if (variableType == TokenTypes::Const) {
                    auto constant = std::make_shared<AssignVariable>(variableName, currentType, currentValue);
                    constant->markAsConstant();
                    if (volatileVar) constant->isVolatile = true;
                    constant->setPosition(startToken, currentToken);
                    declarations.push_back(constant);
                } else {
                    auto assignment = std::make_shared<AssignVariable>(variableName, currentType, currentValue);
                    if (volatileVar) assignment->isVolatile = true;
                    assignment->setPosition(startToken, currentToken);
                    declarations.push_back(assignment);
                }
            }
            
            if (currentToken.getType() == TokenTypes::Comma) {
                eat(TokenTypes::Comma);
            } else {
                break;
            }
            
        } while (true);
        
        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();

        if (declarations.size() > 1) {
            auto block = std::make_shared<BlockStatement>(declarations);
            block->setPosition(startToken, currentToken);
            block->setSpan(span);
            return block;
        } else if (declarations.size() == 1) {
            declarations[0]->setSpan(span);
            return declarations[0];
        }
    }
    
    if (currentToken.getType() != TokenTypes::Semicolon) {
        if (currentToken.getType() == TokenTypes::Increment || currentToken.getType() == TokenTypes::Decrement) {
            DEBUG_LOG("Assigning a unary statement");
            switch (currentToken.getType()) {
                case TokenTypes::Increment:
                    value = std::make_shared<ASTUnaryExpression>(TokenTypes::Increment, assignee, std::dynamic_pointer_cast<GetVariable>(assignee) ? ASTUnaryExpression::Position::Postfix : ASTUnaryExpression::Position::Prefix);
                    break;
                case TokenTypes::Decrement:
                    value = std::make_shared<ASTUnaryExpression>(TokenTypes::Decrement, assignee, std::dynamic_pointer_cast<GetVariable>(assignee) ? ASTUnaryExpression::Position::Postfix : ASTUnaryExpression::Position::Prefix);
                    break;
                default:
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Use valid unary operator ('++' or '--')\n"
                        "2. Check for correct syntax\n"
                        "3. Expected token: '++' or '--', found '%s'",
                        getTokenTypeName(currentToken.getType()).c_str()
                    );
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        Console::formatString("Invalid unary operator, found '%s'", 
                            getTokenTypeName(currentToken.getType()).c_str()),
                        suggestion,
                        span
                    );
                    return nullptr;
            }
            eat(currentToken.getType());
        } else if (isAssignmentExpression(currentToken.getType())) {
            DEBUG_LOG("Assigning a binary or ternary expression");
            Token currentAssignmentOperation = currentToken;
            eat(currentAssignmentOperation.getType());
            
            value = parseExpression();
            if (!value) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Provide a valid right-hand side expression\n"
                    "2. Check for correct syntax\n"
                    "3. Ensure expression is compatible with assignee"
                );
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Failed to parse right-hand side of assignment",
                    suggestion,
                    span
                );
                return nullptr;
            }
            
            switch (currentAssignmentOperation.getType()) {
                case TokenTypes::Assign:
                    break;
                case TokenTypes::PlusAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::Plus, value);
                    break;
                case TokenTypes::MinusAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::Minus, value);
                    break;
                case TokenTypes::DivideAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::Divide, value);
                    break;
                case TokenTypes::MultiplyAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::Multiply, value);
                    break;
                case TokenTypes::ModuloAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::Modulo, value);
                    break;
                case TokenTypes::BitwiseXorAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::BitwiseXor, value);
                    break;
                case TokenTypes::BitwiseAndAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::BitwiseAnd, value);
                    break;
                case TokenTypes::BitwiseOrAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::BitwiseOr, value);
                    break;
                case TokenTypes::ShiftLeftAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::ShiftLeft, value);
                    break;
                case TokenTypes::ShiftRightAssign:
                    value = makeCompoundBinary(assignee, TokenTypes::ShiftRight, value);
                    break;  
                default:
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Use valid assignment operator\n"
                        "2. Valid operators: '=', '+=', '-=', '*=', '/=', '^=', '&=', '|=', '<<=', '>>='\n"
                        "3. Found invalid operator '%s'",
                        getTokenTypeName(currentAssignmentOperation.getType()).c_str()
                    );
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        Console::formatString("Invalid assignment operator '%s'", 
                            getTokenTypeName(currentAssignmentOperation.getType()).c_str()),
                        suggestion,
                        span
                    );
                    return nullptr;
            }
        } else {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Use valid assignment operator\n"
                "2. Valid operators: '=', '+=', '-=', '*=', '/=', '^=', '&=', '|=', '++', '--'\n"
                "3. Found invalid token '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                Console::formatString("Expected assignment operator, found '%s'", 
                    getTokenTypeName(currentToken.getType()).c_str()),
                suggestion,
                span
            );
            return nullptr;
        }
    } else {
        if (type && !type->isNullable()) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide an explicit value for non-nullable type '%s'\n"
                "2. Use '=' followed by a valid expression\n"
                "3. Consider using a nullable type if no initial value is intended",
                type->toString().c_str()
            );
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Non-nullable type '%s' requires an explicit intilializer", 
                    type->toString().c_str()),
                suggestion,
                span
            );
            return nullptr;
        }
        value = std::make_shared<Null>(type);
        if (currentToken.getType() != TokenTypes::Newline &&
            currentToken.getType() != TokenTypes::Semicolon &&
            currentToken.getType() != TokenTypes::EOI) {
            eat(TokenTypes::Semicolon);
        }
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    if (!assignee) {
        if (variableType == TokenTypes::Const) {
            auto constant = std::make_shared<AssignVariable>(variableName, type, value);
            constant->markAsConstant();
            constant->setPosition(startToken, currentToken);
            constant->setSpan(span);
            return constant;
        }
        auto assignment = std::make_shared<AssignVariable>(variableName, type, value);
        assignment->setPosition(startToken, currentToken);
        assignment->setSpan(span);
        return assignment;
    }

    if (auto varGetter = std::dynamic_pointer_cast<GetVariable>(assignee)) {
        auto reassignment = std::make_shared<AssignVariable>(varGetter->getName(), type, value, true);
        reassignment->setPosition(startToken, currentToken);
        reassignment->setSpan(span);
        return reassignment;
    } else if (auto reassignAccess = std::dynamic_pointer_cast<Access>(assignee)) {
        auto accessClone = std::dynamic_pointer_cast<Access>(reassignAccess->clone());
        accessClone->setAssignmentValueTo(value);
        accessClone->setPosition(startToken, currentToken);
        accessClone->setSpan(span);
        // `a.x += b`: let the semantic phase call `can +=` on the member if its type has one.
        if (auto compound = std::dynamic_pointer_cast<ASTBinaryExpression>(value)) {
            if (compound->fromCompound) {
                auto wrapper = std::make_shared<CompoundAccessAssignment>(compound, accessClone);
                wrapper->setPosition(startToken, currentToken);
                wrapper->setSpan(span);
                return wrapper;
            }
        }
        return accessClone;
    }

    std::string suggestion = "To resolve this:\n"
                           "1. Ensure assignee is a variable or accessible member\n"
                           "2. Check for correct identifier or access expression\n"
                           "3. Verify scope and accessibility";
    console.reportError(
        Console::SEMANTIC_ERROR,
        "The assignee is unassignable",
        suggestion,
        span
    );
    return nullptr;
}

} // namespace Omniscript