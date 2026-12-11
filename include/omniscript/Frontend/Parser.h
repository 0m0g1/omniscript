// include\omniscript\Parser.h
#pragma once

#include <omniscript/omniscript_pch.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <map>

using parameterType = std::vector<std::pair<std::string, std::vector<std::vector<std::string>>>>;

namespace Omniscript {

class Parser {
    public:
        Parser(Lexer &lexer) : lexer(lexer), currentToken(lexer.getNextToken()) {}
    
        void setDebugMode(bool state) {
            debugMode = state;
        }
        // Formatting only needs the shape of the text: `include` inside a block is not read from disk or spliced.
        void setFormatMode(bool state) { formatMode_ = state; }
        void setExecution(bool state) {
            executeStatements = state;
        }

        std::vector<std::shared_ptr<Statement>> parse();

        // Token-start positions (1-based line/col) of the first and last token of every statement that
        // parseStatement() produced. Used by the formatter to tell a statement's own line breaks from the
        // breaks between statements.
        struct StatementRange {
            int startLine = 0, startCol = 0, endLine = 0, endCol = 0;
            bool simple = false;   // no body, nothing contextual: the formatter may append a missing `;`
        };
        const std::vector<StatementRange>& statementRanges() const { return statementRanges_; }
        
    private:
        
        std::vector<std::shared_ptr<Statement>> statements;
        
        std::vector<StatementRange> statementRanges_;
        bool formatMode_ = false;
        bool executeStatements = true;
        bool debugMode = false;
        bool inMatchPattern_ = false;   // true while parseMatch reads a pattern: '=>' is the arm arrow there, not '->' access
        int switchNesting_ = 0;   // >0 while parsing the cases of a switch (continue is not allowed there)
        Lexer& lexer;
        Token currentToken;
        Token previousToken;

        
        void parseProgram();                                
        
        void initializeEnvironment();                       
        void initializeFunctions();
        void initializeBuiltInObjects();
        void initializeConstants();

        void expectSemicolonOrNewLine();

        // Span covering the token the parser is currently looking at (for "unexpected token" errors).
        FileSpan errorSpanAtCurrentToken() const {
            FileSpan s;
            std::string path = currentToken.getFilePath();
            if (path.empty()) path = lexer.getFilePath();
            size_t len = currentToken.getValue().size();
            if (len == 0) len = 1;
            s.start.line = currentToken.getLine();
            s.start.col = currentToken.getColumn();
            s.start.filePath = path;
            s.end.line = s.start.line;
            s.end.col = s.start.col + len;
            s.end.filePath = path;
            return s;
        }

        // Message for "expected an identifier" failures; explains reserved keywords.
        std::string expectedIdentifierMessage(const std::string& what) const;
        
        std::shared_ptr<Statement> parseStatement(bool checkForTerminalChar = true); 
        
        std::shared_ptr<Statement> parseInclude();
        std::shared_ptr<Statement> parseModuleImport();
        std::shared_ptr<Statement> parseModule();
        std::shared_ptr<Statement> parseExternFunction();
        std::shared_ptr<Statement> parseIntrinsicFunction();

        std::vector<std::shared_ptr<Statement>> parseParameters();

        std::vector<std::shared_ptr<Statement>> parseArguments(
            TokenTypes start = TokenTypes::LeftParen, 
            TokenTypes end = TokenTypes::RightParen,
            TokenTypes assignOp = TokenTypes::Assign
        );

        std::shared_ptr<Statement> parseFunctionDeclaration(
            parameterType paramTypes = {},
            std::shared_ptr<Type> type = nullptr
        ); 

        std::shared_ptr<Statement> parseFunctionDeclaration(
            const std::string& definedName = "",
            parameterType paramTypes = {},
            std::shared_ptr<Type> type = nullptr
        ); 

        std::shared_ptr<Statement> parseIdentifier();          

        std::shared_ptr<Statement> parseForLoop();               
        std::shared_ptr<Statement> parseBreak();          
        std::shared_ptr<Statement> parseContinue();    
        std::shared_ptr<Statement> parseIfStatement();         
        std::shared_ptr<Statement> parseWhileStatement();      
        std::shared_ptr<Statement> parseDoWhile();             // do { } while (cond);  (contextual keyword)
        std::shared_ptr<Statement> parseSwitch();              // switch (x) { case v: ... default: ... }
        bool isMatchExpressionAhead();                          // `match (x) {` in expression position (not a call named match)
        std::shared_ptr<Statement> parseMatchExpression();      // let v = match (x) { 1 => a, 2, 3 => b, 4...9 => c, _ => d }
        std::shared_ptr<Statement> parseMatch();               // match (x) { 1 => stmt, 2, 3 => { }, 4...9 => stmt, _ => stmt }  (contextual keyword)
        std::shared_ptr<Statement> parseReturnStatement();
        std::shared_ptr<Statement> parseDelete();               // delete p;  
        std::shared_ptr<Statement> parseDefer();                // defer <statement>;  /  defer { }  (contextual keyword)
        std::shared_ptr<Statement> parseTry();                  // try { } catch (e: T) { } catch { }  (contextual keyword)
        std::shared_ptr<Statement> parseThrow();                // throw <expr>;  (contextual keyword)
        std::shared_ptr<Statement> parseArena();                // arena a { ... }  (contextual keyword)
        std::shared_ptr<Statement> parseMoveFunction();         // move(a) function f(...) => R { ... }  (contextual keyword)
        bool isAssignmentExpression(TokenTypes tokenType);
        std::shared_ptr<Statement> parseAssignment(std::shared_ptr<Statement> assignee = nullptr);          
        std::shared_ptr<Statement> parseAssignment(parameterType paramType);      

        std::u32string parseStringLiteral();                   
        std::shared_ptr<Statement> parseStringTemplate();            

        std::shared_ptr<Statement> parseBlock();

        std::shared_ptr<Statement> parseLambdaFunction(
            const std::string& name = "",
            parameterType paramTypes = {},
            std::shared_ptr<Type> type = nullptr
        );

        bool tryParseTypeParametersLookahead(int& i);
        bool checkIfLambdaExpression();
        
        // New lambda parsing helper functions
        int parseParameterList(int startIndex);
        int parseOptionalTypeAnnotation(int startIndex);
        int parseFunctionType(int startIndex);
        int parseFunctionParameters(int startIndex);
        int parseRegularType(int startIndex);
        int parseTypeExpression(int startIndex);
        int parseDottedIdentifier(int startIndex);
        int parseArrayTypes(int startIndex);
        int parseArrayType(int startIndex);
        int parseOptionalDefaultValue(int startIndex);
        int parseOptionalReturnType(int startIndex);
        
        // Lookahead versions for lambda detection (don't report errors)
        int parseParameterListLookahead(int startIndex);
        int parseOptionalReturnTypeLookahead(int startIndex);
        int parseTypeLookahead(int startIndex);
        
        bool isGenericCallOrConstructor();
        std::shared_ptr<Statement> parseStruct();
        std::shared_ptr<Statement> parseEnum();
        std::shared_ptr<Statement> parseNamespace();
        
        std::string generateSpecializedNameForDecleration(
            const std::string &baseName, 
            const std::vector<std::pair<std::string, std::vector<std::string>>> &types
        );
        
        std::string generateSpecializedNameForCall(
            const std::string &baseName, 
            const std::vector<std::string> &typeParams
        );

        std::vector<std::string> parseType();
        std::vector<std::string> parseTypeParametersForCall();
        parameterType parseTypeParametersForDeclaration();
        
        std::shared_ptr<Statement> parseObject();
        std::shared_ptr<Statement> parseClass();
        MemberModifiers parseMemberModifiers();

        // Operator overloading (`can <op> (params) => ret { body }`).
        // `canIdx` is the lexer lookahead index of the contextual keyword `can` (0 = the current token).
        // True when an operator token and then `(` follow; fills the method suffix ("+", "[]=", "unary-" ...)
        // and the number of tokens the operator spells.
        bool matchOperatorAfterCan(int canIdx, std::string& opName, int& opTokens);
        // True at `T can <op> (`, `A.B can <op> (` or `T<U> can <op> (` (out-of-struct operator, statement level).
        bool isOutOfStructOperatorAhead();
        // `T can <op> (params) => ret { body }`  and  `T<U> can <op> (params) => ret { body }`
        std::shared_ptr<Statement> parseOutOfStructOperator();

        // Interfaces (Stage C1: parsing and registration only; no conformance check or codegen yet).
        // `interface` is a soft keyword: only at `interface Name {`.
        bool isInterfaceAhead();
        std::shared_ptr<Statement> parseInterface();       // interface Shape { area() => f64; }
        // `T can I, J` (statement level, `;` terminated, dotted type names allowed, no generics yet).
        bool isCanInterfaceAhead();
        std::shared_ptr<Statement> parseCanInterface();
        // `can A, B` after a type header; the current token must be `can`. Returns the interface names.
        std::vector<std::string> parseCanInterfaceList();

        
        std::shared_ptr<Statement> parseTernaryExpression();   
        std::shared_ptr<Statement> parseBinaryExpression();   
        std::shared_ptr<Statement> parseUnaryExpression();

        std::shared_ptr<Statement> parseExpression();         
        std::shared_ptr<Statement> logicalOrExpression();
        std::shared_ptr<Statement> logicalAndExpression();
        std::shared_ptr<Statement> comparisonExpression();
        std::shared_ptr<Statement> term();                    
        std::shared_ptr<Statement> factor();                  
        std::shared_ptr<Statement> parseAs();                  
        std::shared_ptr<Statement> parseTypeDeclaration();                  
        std::shared_ptr<Statement> parseUsingAlias();                  

        void eat(TokenTypes expectedType, const std::string& errorMessage = "");
        void eat(TokenTypes expectedType, const std::function<void()>& errorHandler);
};

// Interface registry (filled by the parser, read by the semantic checks; defined in ParseObjects.cpp).
struct InterfaceMethodSig {
    std::string name;
    std::vector<std::shared_ptr<Type>> paramTypes;   // without `this`
    std::shared_ptr<Type> returnType;
};
struct InterfaceInfo {
    std::string name;
    std::vector<InterfaceMethodSig> methods;
};
std::map<std::string, InterfaceInfo>& interfaceRegistry();                      // interface name -> signatures
std::map<std::string, std::vector<std::string>>& typeInterfaces();              // type name -> interfaces it promises
// Clears the interface registries (interfaceRegistry, typeInterfaces, interfaceSlotImpl). They are process-wide, so a
// second parse in the same process (AOT re-parse, --watch, tools) otherwise reports "already declared" and doubled promises.
// Call once before parsing a new program, never between the files of one program.
void resetInterfaceRegistries();

// Parses `source` silently (no diagnostics printed or logged) and returns the statement ranges.
// Returns false if the text did not parse cleanly; `out` is then empty and must not be trusted.
bool parseStatementRanges(const std::string& source, const std::string& filePath,
                          std::vector<Parser::StatementRange>& out);

} // namespace Omniscript

// Parse errors that point at the token the parser is looking at. SYNTAX_ERROR_F passes no span, so its diagnostic
// named only the compiler's own source line and never said where in the user's file the problem is.
// Use inside Parser member functions (and lambdas that capture `this`).
#define SYNTAX_ERROR_AT_TOKEN_F(format, ...) console.reportError(Console::ErrorType::SYNTAX_ERROR, Console::formatString("%s (in %s at %s:%d)", Console::formatString(format, __VA_ARGS__).c_str(), __func__, __FILE__, __LINE__), errorSpanAtCurrentToken())