#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <cstdlib>
#include <streambuf>

namespace Omniscript {
// Entry point for parsing the program
std::vector<std::shared_ptr<Statement>> Parser::parse() {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    initializeEnvironment();
    parseProgram(); // Start parsing the program

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    // Set spans on all statements
    // for (auto& stmt : statements) {
    //     if (stmt && !stmt->hasSpan()) {
    //         stmt->setSpan(span);
    //     }
    // }

    return this->statements;
}

void Parser::initializeEnvironment() {
    initializeBuiltInObjects();
    initializeConstants();
    initializeFunctions();
}

void Parser::initializeBuiltInObjects() {
    // Placeholder for future initialization logic
}

void Parser::initializeConstants() {
    // Placeholder for future initialization logic
}

void Parser::initializeFunctions() {
    // Placeholder for future initialization logic
}

// Message for "expected an identifier" failures; explains reserved keywords.
std::string Parser::expectedIdentifierMessage(const std::string& what) const {
    TokenTypes t = currentToken.getType();
    if (Token::isKeywordType(t)) {
        std::string word = currentToken.getValue();
        if (word.empty()) word = getTokenTypeName(t);
        std::string msg = "'" + word + "' is a reserved keyword and can't be used as a " +
                            what + ". Try renaming it";
        const auto& alts = Lexer::keywordAlternatives(word);
        if (!alts.empty()) {
            msg += " (e.g. ";
            for (size_t i = 0; i < alts.size(); ++i) {
                if (i) msg += " or ";
                msg += "'" + alts[i] + "'";
            }
            msg += ")";
        }
        return msg + ".";
    }
    return "Expected identifier for " + what + ", found '" + getTokenTypeName(t) + "'";
}
        

// Set by a parse routine that already reported a specific error before returning nullptr, so parseProgram
// does not add the generic "Failed to parse statement" on top of it.
bool g_errorAlreadyReported = false;

void Parser::parseProgram() {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    DEBUG_LOG();
    DEBUG_LOG("Parsing the script");
    DEBUG_LOG("==================");
    DEBUG_LOG();
    
    while (currentToken.getType() != TokenTypes::EOI) {
        // Skip empty lines/newlines at the top level
        if (currentToken.getType() == TokenTypes::Newline) {
            eat(TokenTypes::Newline);
            continue;
        }
        
        // Per-statement span: the program-level span above starts at the first token
        // and would make every failure report that same stale location.
        FileSpan stmtSpan;
        stmtSpan.start.line = currentToken.getLine();
        stmtSpan.start.col = currentToken.getColumn();
        stmtSpan.start.filePath = currentToken.getFilePath();

        const int errorsBefore = console.getErrorCount();
        auto stmt = parseStatement();
        if (!stmt) {
            stmtSpan.end.line = previousToken.getLine();
            stmtSpan.end.col = previousToken.getColumn();
            stmtSpan.end.filePath = previousToken.getFilePath();
            // No token was consumed (previousToken is before the failure): never let the span end before it starts.
            if (stmtSpan.end.line < stmtSpan.start.line ||
                (stmtSpan.end.line == stmtSpan.start.line && stmtSpan.end.col < stmtSpan.start.col)) {
                stmtSpan.end.line = stmtSpan.start.line;
                stmtSpan.end.col = stmtSpan.start.col;
                stmtSpan.end.filePath = stmtSpan.start.filePath;
            }

            // Enhanced error reporting with source location (skipped when a specific error was already reported)
            // (a parse routine that reported its own error did not necessarily set the flag, so also compare the count)
            if (g_errorAlreadyReported || console.getErrorCount() > errorsBefore) {
                g_errorAlreadyReported = false;
            } else {
                REPORT_ERROR_WITH_SPAN_AND_SUGGESTION(
                    Console::SYNTAX_ERROR,
                    "Failed to parse statement",
                    "To resolve this:\n1. Verify statement syntax\n2. Check for valid statement types\n3. Ensure proper declaration",
                    stmtSpan
                );
            }
            
            // Recover by skipping the rest of the broken statement. Resuming after a single token made every
            // remaining token of the line start a "statement" of its own: one mistake produced a chain of errors.
            // Stop after the next newline or ';' outside braces, or after a '}' that closes an enclosing block.
            {
                int depth = 0;
                while (currentToken.getType() != TokenTypes::EOI) {
                    const TokenTypes t = currentToken.getType();
                    if (t == TokenTypes::RightBrace && depth == 0) { eat(t); break; }
                    if ((t == TokenTypes::Newline || t == TokenTypes::Semicolon) && depth == 0) { eat(t); break; }
                    if (t == TokenTypes::LeftBrace) ++depth;
                    else if (t == TokenTypes::RightBrace) --depth;
                    eat(t);   // always consumes a token, so the loop makes progress
                }
            }
            continue; // Continue to avoid crashing, but report error
        }
        statements.push_back(stmt);
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();
    
    DEBUG_LOG();
    DEBUG_LOG("Done parsing the script");
    DEBUG_LOG("=======================");
    DEBUG_LOG();
}

void Parser::eat(TokenTypes expectedType, const std::string& err) {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    if (currentToken.getType() == expectedType) {
        previousToken = currentToken;
        currentToken = lexer.getNextToken();
        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();
    } else {
        // Enhanced error reporting with automatic source location
        std::string suggestion = Console::formatString(
            "To resolve this:\n1. Ensure the correct token is used\n2. Check syntax around line %d, column %d\n3. %s",
            static_cast<int>(currentToken.getLine()), static_cast<int>(currentToken.getColumn()), err.c_str()
        );

        // Report at the offending token (the macro variant carried no location)
        span.end.line = currentToken.getLine();
        span.end.col = currentToken.getColumn();
        span.end.filePath = currentToken.getFilePath();
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected token type: %s, found '%s'",
                getTokenTypeName(expectedType).c_str(),
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
        
        // Do not swallow the offending token when a terminator is missing: it belongs to the
        // next statement. For other mismatches consume it so loops always make progress.
        if (expectedType != TokenTypes::Semicolon && expectedType != TokenTypes::Newline
            && currentToken.getType() != TokenTypes::EOI) {
            previousToken = currentToken;
            currentToken = lexer.getNextToken();
        }
    }
}

void Parser::eat(TokenTypes expectedType, const std::function<void()>& errorHandler) {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    if (currentToken.getType() == expectedType) {
        previousToken = currentToken;
        currentToken = lexer.getNextToken();
        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();
    } else {
        errorHandler();
        if (expectedType != TokenTypes::Semicolon && expectedType != TokenTypes::Newline
            && currentToken.getType() != TokenTypes::EOI) {
            previousToken = currentToken;
            currentToken = lexer.getNextToken();
        }
    }
}

void Parser::expectSemicolonOrNewLine() {
    FileSpan span;
    span.start.line = currentToken.getLine();
    span.start.col = currentToken.getColumn();
    span.start.filePath = currentToken.getFilePath();

    if (currentToken.getType() == TokenTypes::Semicolon) {
        eat(TokenTypes::Semicolon, [&]() {
            SYNTAX_ERROR_AT_TOKEN_F("Expected ';' to end statement, found '%s'", 
                          getTokenTypeName(currentToken.getType()).c_str());
        });
        
        // Optional newline after semicolon
        if (currentToken.getType() == TokenTypes::Newline) {
            eat(TokenTypes::Newline, [&]() {
                SYNTAX_ERROR_AT_TOKEN_F("Expected newline after semicolon, found '%s'", 
                              getTokenTypeName(currentToken.getType()).c_str());
            });
        }
    } else if (currentToken.getType() == TokenTypes::Newline) {
        eat(TokenTypes::Newline, [&]() {
            SYNTAX_ERROR_AT_TOKEN_F("Expected newline to end statement, found '%s'", 
                          getTokenTypeName(currentToken.getType()).c_str());
        });
    }
    // If neither semicolon nor newline, that's okay - some statements don't require terminators

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();
}

namespace {
struct NullBuf : std::streambuf {
    int overflow(int c) override { return c; }
};
} // namespace

bool parseStatementRanges(const std::string& source, const std::string& filePath,
                          std::vector<Parser::StatementRange>& out) {
    out.clear();

    // Keep the parse silent: no output, no omniscript_errors.log entries, no process exit on fatal diagnostics.
#ifdef _WIN32
    _putenv_s("OMNISCRIPT_NO_ERROR_LOG", "1");
#else
    setenv("OMNISCRIPT_NO_ERROR_LOG", "1", 1);
#endif
    NullBuf nullBuf;
    std::streambuf* savedOut = std::cout.rdbuf(&nullBuf);
    std::streambuf* savedErr = std::cerr.rdbuf(&nullBuf);
    console.beginBuild();               // resets the error count and the "already shown" set
    console.setThrowOnFatal(true);

    bool ok = false;
    try {
        Lexer lexer(source, filePath);
        Parser parser(lexer);
        parser.setExecution(false);
        parser.setFormatMode(true);
        parser.parse();
        ok = console.getErrorCount() == 0;
        if (ok) out = parser.statementRanges();
    } catch (...) {
        ok = false;
    }

    console.setThrowOnFatal(false);
    console.beginBuild();
    std::cout.rdbuf(savedOut);
    std::cerr.rdbuf(savedErr);
    if (!ok) out.clear();
    return ok;
}

} // namespace Omniscript