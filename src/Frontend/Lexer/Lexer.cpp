#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Core/Console.h>
#include <omniscript/Core/utils.h>
#include <stdexcept>
#include <cctype>
#include <algorithm>
#include <sstream>
#include <regex>

namespace Omniscript {

const std::unordered_map<std::string, TokenTypes> Lexer::keywordMap_ = {
    {"if", TokenTypes::If}, {"else", TokenTypes::Else}, {"while", TokenTypes::While},
    {"for", TokenTypes::For}, {"continue", TokenTypes::Continue}, {"break", TokenTypes::Break},
    {"return", TokenTypes::Return}, {"function", TokenTypes::Function}, {"fn", TokenTypes::Function},
    {"let", TokenTypes::Let}, {"var", TokenTypes::Let}, {"namespace", TokenTypes::Namespace},
    {"using", TokenTypes::Using}, {"new", TokenTypes::New}, {"delete", TokenTypes::Delete},
    {"struct", TokenTypes::Struct}, {"class", TokenTypes::Class}, {"extends", TokenTypes::Extends},
    {"variant", TokenTypes::Variant}, {"any", TokenTypes::Any}, {"enum", TokenTypes::Enum},
    {"public", TokenTypes::Public}, {"private", TokenTypes::Private}, {"protected", TokenTypes::Protected},
    {"override", TokenTypes::Override}, {"virtual", TokenTypes::Virtual}, {"static", TokenTypes::Static},
    {"final", TokenTypes::Final}, {"abstract", TokenTypes::Abstract}, {"const", TokenTypes::Const}, {"true", TokenTypes::True},
    {"false", TokenTypes::False}, {"nullptr", TokenTypes::Nullptr}, {"null", TokenTypes::Null},
    {"xor", TokenTypes::LogicalXor}, {"include", TokenTypes::Include}, {"import", TokenTypes::Import},
    {"from", TokenTypes::From}, {"module", TokenTypes::Module}, {"mod", TokenTypes::Module},
    {"extern", TokenTypes::Extern}, {"intrinsic", TokenTypes::Intrinsic}, {"volatile", TokenTypes::Volatile},
    {"as", TokenTypes::As}, {"type", TokenTypes::Type}
};

// Alternative names offered when a keyword is used where an identifier is required.
// Keywords not listed here simply get no suggestion ("Try renaming it.").
static const std::unordered_map<std::string, std::vector<std::string>> kKeywordAlternatives = {
    {"mod", {"modulo", "remainder"}},       {"module", {"moduleName", "unit"}},
    {"type", {"kind", "typeName"}},         {"from", {"source", "origin"}},
    {"new", {"create", "make"}},            {"delete", {"remove", "erase"}},
    {"class", {"klass", "cls"}},            {"struct", {"record"}},
    {"enum", {"enumeration"}},              {"namespace", {"scope", "ns"}},
    {"using", {"usage"}},                   {"static", {"isStatic"}},
    {"any", {"anything"}},                  {"variant", {"variantValue"}},
    {"final", {"isFinal", "last"}},         {"const", {"constant"}},
    {"extern", {"external"}},               {"include", {"includes"}},
    {"import", {"importer"}},               {"null", {"nothing", "empty"}},
    {"volatile", {"isVolatile"}},           {"as", {"asType"}},
    {"xor", {"exclusiveOr"}},               {"public", {"isPublic"}},
    {"private", {"isPrivate"}},             {"protected", {"isProtected"}},
    {"override", {"overridden"}},           {"virtual", {"isVirtual"}},
    {"extends", {"parent", "base"}},        {"intrinsic", {"builtin"}},
    {"abstract", {"isAbstract"}}
};

bool Lexer::isKeywordWord(const std::string& word) {
    return keywordMap_.count(LexerUtils::toLowerCaseString(word)) > 0;
}

const std::vector<std::string>& Lexer::keywordAlternatives(const std::string& word) {
    static const std::vector<std::string> none;
    auto it = kKeywordAlternatives.find(LexerUtils::toLowerCaseString(word));
    return it != kKeywordAlternatives.end() ? it->second : none;
}

const std::unordered_set<std::string> Lexer::reservedWords_ = {
    "if", "else", "while", "for", "function", "fn", "let", "var",
    "const", "true", "false", "null", "nullptr", "return", "break",
    "continue", "struct", "class", "enum", "namespace", "using",
    "public", "private", "protected", "static", "virtual", "override",
    "final", "extern", "intrinsic", "volatile", "new", "delete",
    // "this", todo: handle this differently 
    "super", "extends", "implements", "import", "export",
    "module", "async", "await", "yield", "typeof", "instanceof"
};

// Initialize isIdentifierStartTable_ (A-Z, _, a-z)
const std::array<bool, 256> Lexer::isIdentifierStartTable_ = []() {
    std::array<bool, 256> arr = {};
    for (int i = 65; i <= 90; ++i) arr[i] = true;  // A-Z
    arr[95] = true;                                // _
    for (int i = 97; i <= 122; ++i) arr[i] = true; // a-z
    return arr;
}();

// Initialize isIdentifierContinuationTable_ (0-9, A-Z, _, a-z)
const std::array<bool, 256> Lexer::isIdentifierContinuationTable_ = []() {
    std::array<bool, 256> arr = {};
    for (int i = 48; i <= 57; ++i) arr[i] = true;  // 0-9
    for (int i = 65; i <= 90; ++i) arr[i] = true;  // A-Z
    arr[95] = true;                                // _
    for (int i = 97; i <= 122; ++i) arr[i] = true; // a-z
    return arr;
}();

// Initialize isDigitTable_ (0-9)
const std::array<bool, 256> Lexer::isDigitTable_ = []() {
    std::array<bool, 256> arr = {};
    for (int i = 48; i <= 57; ++i) arr[i] = true;  // 0-9
    return arr;
}();

// Initialize isHexDigitTable_ (0-9, A-F, a-f)
const std::array<bool, 256> Lexer::isHexDigitTable_ = []() {
    std::array<bool, 256> arr = {};
    for (int i = 48; i <= 57; ++i) arr[i] = true;  // 0-9
    for (int i = 65; i <= 70; ++i) arr[i] = true;  // A-F
    for (int i = 97; i <= 102; ++i) arr[i] = true; // a-f
    return arr;
}();

// Initialize isWhitespaceTable_ (tab, newline, carriage return, space)
const std::array<bool, 256> Lexer::isWhitespaceTable_ = []() {
    std::array<bool, 256> arr = {};
    arr[9] = true;   // Tab
    arr[10] = true;  // Newline
    arr[13] = true;  // Carriage return
    arr[32] = true;  // Space
    return arr;
}();

Lexer::Lexer(const std::string& source, const std::string& filePath, const LexerConfig& config)
    : source_(source)
    , sourceFilePath_(filePath)
    , currentPosition_(0)
    , line_(1)
    , column_(1)
    , config_(config)
    , cachePosition_(0)
    , debugMode_(false)
{
    stats_.totalCharacters = source_.length();
}

Token Lexer::getNextToken() {
    if (pendingNewlineToken_.has_value()) {
        Token token = pendingNewlineToken_.value();
        pendingNewlineToken_ = std::nullopt;
        updateStatistics(token);
        if (debugMode_) debugPrintToken(token);
        return token;
    }

    skipWhitespace();

    if (isAtEnd()) {
        Token eoi = TokenFactory::createEOI(line_, column_, sourceFilePath_);
        updateStatistics(eoi);
        if (debugMode_) debugPrintToken(eoi);
        return eoi;
    }

    char currentChar = getCurrentChar();
    size_t startLine = line_;
    size_t startColumn = column_;

    try {
        if (currentChar == '/' && (peek() == '/' || peek() == '*')) {
            Token commentResult = handleComments();
            if (commentResult.getType() != TokenTypes::Invalid) {
                updateStatistics(commentResult);
                if (debugMode_) debugPrintToken(commentResult);
                return commentResult;
            }
        }

        currentChar = getCurrentChar();

        bool isRawStringPrefix = config_.allowRawStrings && isRawStringStart(currentChar);

        if (isIdentifierStart(currentChar) && !isRawStringPrefix) {
            const size_t wordStart = currentPosition_;
            Token token = parseIdentifierOrKeyword();

            // Member access: after `.`, `?.` or `::` *any* keyword is just a member name, so
            // `Str.StringBuilder.new()`, `x.delete()` and `T.Mutex.new` work. A doubled dot (`..`,
            // `...`: range / spread) is not member access, so `...new Foo()` keeps `new` a keyword.
            if (token.getType() != TokenTypes::Identifier &&
                isKeywordWord(source_.substr(wordStart, currentPosition_ - wordStart))) {
                size_t mb = wordStart;
                while (mb > 0 && (source_[mb - 1] == ' ' || source_[mb - 1] == '\t')) --mb;
                const bool afterDot = mb > 0 && source_[mb - 1] == '.' && !(mb > 1 && source_[mb - 2] == '.');
                const bool afterScope = mb > 1 && source_[mb - 1] == ':' && source_[mb - 2] == ':';
                if (afterDot || afterScope) {
                    token = TokenFactory::createIdentifier(
                        source_.substr(wordStart, currentPosition_ - wordStart),
                        token.getLine(), token.getColumn(), token.getFilePath());
                }
            }

            // Soft (contextual) keywords: these words only mean something at the start of a
            // declaration. Anywhere else they are ordinary identifiers, so `module: u64;` as a struct
            // field, `x.module = v` and `foo(import)` all work without renaming.
            switch (token.getType()) {
                case TokenTypes::Module:
                case TokenTypes::Import:
                case TokenTypes::From:
                case TokenTypes::As:
                case TokenTypes::Type:
                case TokenTypes::Include:
                case TokenTypes::Using:
                case TokenTypes::Namespace:
                case TokenTypes::Variant:
                case TokenTypes::Any:
                case TokenTypes::Final:
                case TokenTypes::Abstract:
                case TokenTypes::Override:
                case TokenTypes::Virtual:
                case TokenTypes::Volatile:
                case TokenTypes::Intrinsic:
                case TokenTypes::Extends:
                case TokenTypes::LogicalXor:
                case TokenTypes::Extern:
                case TokenTypes::Public:
                case TokenTypes::Private:
                case TokenTypes::Protected:
                case TokenTypes::Function:
                case TokenTypes::Static: {
                    bool asIdentifier = false;

                    // Member access: `a.module`, `A::module` (previous significant char on this line).
                    size_t b = wordStart;
                    while (b > 0 && (source_[b - 1] == ' ' || source_[b - 1] == '\t')) --b;
                    if (b > 0 && source_[b - 1] == '.') asIdentifier = true;
                    if (b > 1 && source_[b - 1] == ':' && source_[b - 2] == ':') asIdentifier = true;

                    // Context helpers for type-position and operator keywords.
                    const char prevCh = b > 0 ? source_[b - 1] : '\0';
                    // Type position: after `:` (not `::`), `<`, `>` (`->`, generics), `|`, or `as`.
                    bool typePosition = (prevCh == ':' && !(b > 1 && source_[b - 2] == ':')) ||
                                        prevCh == '<' || prevCh == '>' || prevCh == '|';
                    if (!typePosition && b >= 2 && source_.compare(b - 2, 2, "as") == 0 &&
                        (b == 2 || !LexerUtils::isIdentifierChar(source_[b - 3]))) {
                        typePosition = true;
                    }
                    // First significant character after this word on the same line.
                    size_t a = currentPosition_;
                    while (a < source_.length() && (source_[a] == ' ' || source_[a] == '\t')) ++a;
                    const char afterCh = a < source_.length() ? source_[a] : '\0';

                    // Otherwise decide by what follows: a declaration needs a specific next token.
                    if (!asIdentifier) {
                        const TokenTypes next = peekToken(1).getType();
                        switch (token.getType()) {
                            case TokenTypes::Module:    // module Name ...
                                asIdentifier = next != TokenTypes::Identifier;
                                break;
                            case TokenTypes::Import:    // import "path" | import Name | import { ... } | import *
                                asIdentifier = !(next == TokenTypes::StringLiteral || next == TokenTypes::Identifier ||
                                                 next == TokenTypes::LeftBrace || next == TokenTypes::Multiply);
                                break;
                            case TokenTypes::From:      // import ... from "path"
                                asIdentifier = next != TokenTypes::StringLiteral;
                                break;
                            case TokenTypes::Type:      // type Name = ...
                            case TokenTypes::Namespace: // namespace Name { ... }
                            case TokenTypes::Extends:   // class A extends B
                                asIdentifier = next != TokenTypes::Identifier;
                                break;
                            case TokenTypes::Include:   // include "path"
                                asIdentifier = next != TokenTypes::StringLiteral;
                                break;
                            case TokenTypes::Using:     // using Name | using namespace Name
                                asIdentifier = !(next == TokenTypes::Identifier || next == TokenTypes::Namespace);
                                break;
                            case TokenTypes::Any:       // only a type name: `x: any`, `as any`, `Array<any>`
                                asIdentifier = !typePosition;
                                break;
                            case TokenTypes::Variant:   // variant Name { ... } | type position
                                asIdentifier = !(typePosition || next == TokenTypes::Identifier);
                                break;
                            case TokenTypes::LogicalXor: // `a xor b` needs a left operand and a right operand
                                asIdentifier = prevCh == '\0' || std::string("(,=:{;[").find(prevCh) != std::string::npos ||
                                               afterCh == '\0' || std::string(",);:=]}.").find(afterCh) != std::string::npos;
                                break;
                            case TokenTypes::As:        // expr as Type | import * as name
                                asIdentifier = !(next == TokenTypes::Identifier || Token::isKeywordType(next));
                                break;
                            case TokenTypes::Extern:    // extern "C" ... | extern fn/let/const ...
                                asIdentifier = !(next == TokenTypes::StringLiteral || next == TokenTypes::Function ||
                                                 next == TokenTypes::Let || next == TokenTypes::Const ||
                                                 next == TokenTypes::Identifier);
                                break;
                            case TokenTypes::Function:
                                // `fn Name(...)` = declaration; `fn(...) => ...` = function type.
                                // Everything else (`.fn`, `fn:`, `fn,`, `fn =`, `fn)`) = identifier.
                                // `function` is never demoted — only the two-letter form is soft.
                                if (token.getValue() == "fn") {
                                    asIdentifier = !(next == TokenTypes::Identifier ||
                                                    next == TokenTypes::LeftParen);
                                }
                                break;
                            default:                    // modifiers: public/private/protected/static <something>
                                // `~` too: `virtual ~destructor()` / `public ~destructor()` (a modifier before a destructor).
                                asIdentifier = !(next == TokenTypes::Identifier || next == TokenTypes::Tilde ||
                                                 Token::isKeywordType(next));
                                break;
                        }
                    }

                    if (asIdentifier) {
                        token = TokenFactory::createIdentifier(
                            source_.substr(wordStart, currentPosition_ - wordStart),
                            token.getLine(), token.getColumn(), token.getFilePath());
                    }
                    break;
                }
                default:
                    break;
            }
            updateStatistics(token);
            if (debugMode_) debugPrintToken(token);
            return token;
        }

        if (isQuote(currentChar) || isRawStringPrefix || (config_.allowTemplateStrings && currentChar == '`')) {
            Token stringToken = getStringToken(currentChar);
            updateStatistics(stringToken);
            if (debugMode_) debugPrintToken(stringToken);
            return stringToken;
        }

        if (isDigit(currentChar) || (currentChar == '.' && isDigit(peek()))) {
            Token numberLiteral = getNumberLiterals(currentChar);
            updateStatistics(numberLiteral);
            if (debugMode_) debugPrintToken(numberLiteral);
            return numberLiteral;
        }

        Token operatorToken = getOperator(currentChar);
        updateStatistics(operatorToken);
        if (debugMode_) debugPrintToken(operatorToken);
        return operatorToken;

    } catch (const std::exception& e) {
        console.reportError(Console::ErrorType::INTERNAL_ERROR,
            "Internal lexer error: " + std::string(e.what()),
            "Please report this as a bug",
            FileSpan{startLine, startColumn, line_, column_, sourceFilePath_});
        Token errorToken = TokenFactory::createInvalid("lexer error", startLine, startColumn, sourceFilePath_);
        updateStatistics(errorToken);
        if (debugMode_) debugPrintToken(errorToken);
        return errorToken;
    }
}

Token Lexer::peekToken(unsigned long long offset) {
    // Check if the token is already in the cache
    // Todo:: cache lookahead tokens
    // if (offset < tokenCache_.size()) {
    //     return getCachedToken(offset);
    // }

    // Save current lexer state to restore after peeking
    size_t savedPosition = currentPosition_;
    size_t savedLine = line_;
    size_t savedColumn = column_;
    std::optional<Token> savedPendingNewline = pendingNewlineToken_;
    size_t savedCachePosition = cachePosition_;
    LexerStats savedStats = stats_;
    std::vector<int> savedTemplateDepth = templateBraceDepth_;

    // Advance to the desired offset by getting tokens
    Token token;
    for (unsigned long long i = 0; i < offset; i++) {
        token = getNextToken();
        if (token.getType() == TokenTypes::EOI) {
            break;
        }
    }

    // Todo:: handle caching here
    // for (unsigned long long i = tokenCache_.size(); i <= offset; ++i) {
    //     token = getNextToken();
    //     cacheToken(token);
    //     if (token.getType() == TokenTypes::EOI) {
    //         break;
    //     }
    // }

    // Restore lexer state
    currentPosition_ = savedPosition;
    line_ = savedLine;
    column_ = savedColumn;
    pendingNewlineToken_ = savedPendingNewline;
    cachePosition_ = savedCachePosition;
    stats_ = savedStats;
    templateBraceDepth_ = savedTemplateDepth;

    return token;
}

void Lexer::skipWhitespace() {
    while (!isAtEnd() && isWhitespace(getCurrentChar())) {
        char c = getCurrentChar();
        (void)c;
        advance();
    }
}

Token Lexer::handleComments() {
    char currentChar = getCurrentChar();
    char nextChar = peek();
    if (currentChar == '/' && nextChar == '/') {
        return handleSingleLineComment();
    }
    if (currentChar == '/' && nextChar == '*') {
        return handleMultiLineComment();
    }
    return TokenFactory::createInvalid("", line_, column_, sourceFilePath_);
}

Token Lexer::handleSingleLineComment() {
    size_t startLine = line_;
    size_t startColumn = column_;

    // A doc comment must be the first thing on its line: `let a = 1; /// note` is a plain comment.
    bool firstOnLine = true;
    for (size_t p = currentPosition_; p > 0; --p) {
        const char c = source_[p - 1];
        if (c == '\n' || c == '\r') break;
        if (c != ' ' && c != '\t') { firstOnLine = false; break; }
    }

    advance(2); // Skip //
    stats_.commentCount++;

    // `///` starts a doc line and `//!` a module-doc line. `////` (a banner) is an ordinary comment.
    const bool isDoc = firstOnLine && getCurrentChar() == '/' && peek() != '/';
    const bool isModuleDoc = firstOnLine && getCurrentChar() == '!';
    if (isDoc || isModuleDoc) {
        advance();                                              // the third character
        if (getCurrentChar() == ' ') advance();                 // one optional space after the marker
        std::string text;
        while (!isAtEnd() && !isNewline(getCurrentChar())) {
            text += getCurrentChar();
            advance();
        }
        (isDoc ? docLines_ : moduleDocLines_)[startLine] = text;
        return getNextToken();
    }

    while (!isAtEnd() && !isNewline(getCurrentChar())) {
        advance();
    }
    return getNextToken();
}

std::vector<Lexer::DocBlock> Lexer::docBlocks() const {
    std::vector<DocBlock> blocks;
    for (const auto& [line, text] : docLines_) {
        if (!blocks.empty() && blocks.back().lastLine + 1 == line) {
            blocks.back().lastLine = line;
            blocks.back().text += "\n" + text;
        } else {
            DocBlock b;
            b.firstLine = line;
            b.lastLine = line;
            b.text = text;
            blocks.push_back(b);
        }
    }
    return blocks;
}

std::string Lexer::docFor(size_t declLine) const {
    for (const auto& b : docBlocks()) {
        if (b.lastLine + 1 == declLine) return b.text;
    }
    return "";
}

std::string Lexer::moduleDoc() const {
    std::string out;
    for (const auto& [line, text] : moduleDocLines_) {
        if (!out.empty()) out += "\n";
        out += text;
    }
    return out;
}

Token Lexer::handleMultiLineComment() {
    size_t startLine = line_;
    size_t startColumn = column_;
    int nestingDepth = 1;
    advance(2); // Skip /*
    stats_.commentCount++;

    while (nestingDepth > 0 && !isAtEnd()) {
        if (getCurrentChar() == '/' && peek() == '*' && config_.allowNestedComments) {
            if (nestingDepth >= static_cast<int>(config_.maxCommentDepth)) {
                console.reportError(Console::ErrorType::SYNTAX_ERROR,
                    "Comment nesting too deep",
                    "Consider reducing comment nesting or using single-line comments",
                    FileSpan{startLine, startColumn, line_, column_, sourceFilePath_});
                break;
            }
            nestingDepth++;
            advance(2);
        } else if (getCurrentChar() == '*' && peek() == '/') {
            nestingDepth--;
            advance(2);
        } else {
            advance(); // handles newlines and line counting itself
        }
    }

    if (nestingDepth > 0) {
        console.reportError(Console::ErrorType::SYNTAX_ERROR,
            "Unclosed multi-line comment",
            "Close the comment with '*/'",
            FileSpan{startLine, startColumn, line_, column_, sourceFilePath_});
        return TokenFactory::createInvalid("", startLine, startColumn, sourceFilePath_);
    }

    return getNextToken();
}

Token Lexer::handleUnexpectedCharacter(char currentChar) {
    console.reportError(Console::ErrorType::SYNTAX_ERROR,
        "Unexpected character: " + std::string(1, currentChar),
        "Check for valid tokens or syntax",
        FileSpan{line_, column_, line_, column_, sourceFilePath_});
    return TokenFactory::createInvalid(std::string(1, currentChar), line_, column_, sourceFilePath_);
}

char Lexer::getCurrentChar() const {
    return isAtEnd() ? '\0' : source_[currentPosition_];
}

char Lexer::peek(int offset) const {
    size_t pos = currentPosition_ + offset;
    return pos < source_.length() ? source_[pos] : '\0';
}

std::string Lexer::peekString(size_t length) const {
    if (currentPosition_ + length > source_.length()) {
        return source_.substr(currentPosition_);
    }
    return source_.substr(currentPosition_, length);
}

void Lexer::advance(size_t count) {
    for (size_t i = 0; i < count && !isAtEnd(); ++i) {
        char c = getCurrentChar();
        if (isNewline(c)) {
            size_t newlineColumn = column_;
            if (c == '\r' && peek() == '\n') {
                currentPosition_ += 2; // \r\n is one line break
                i++;
            } else {
                currentPosition_++; // Skip \n or lone \r
            }
            line_++;
            column_ = 1;
            stats_.totalLines++;
        } else {
            column_++;
            currentPosition_++;
        }
    }
}

void Lexer::advanceLine() {
    line_++;
    column_ = 1;
    stats_.totalLines++;
    if (!isAtEnd()) {
        currentPosition_++;
    }
}

void Lexer::updatePositionFromToken(const Token& token) {
    line_ = token.getLine();
    column_ = token.getColumn();
}

bool Lexer::isIdentifierStart(char c) const {
    if (c < 128) {
        return isIdentifierStartTable_[static_cast<unsigned char>(c)];
    }
    return config_.allowUnicodeIdentifiers && isUnicodeIdentifierStart(static_cast<uint32_t>(c));
}

bool Lexer::isIdentifierContinuation(char c) const {
    if (c < 128) {
        return isIdentifierContinuationTable_[static_cast<unsigned char>(c)];
    }
    return config_.allowUnicodeIdentifiers && isUnicodeIdentifierContinuation(static_cast<uint32_t>(c));
}

bool Lexer::isDigit(char c) const {
    return c < 128 && isDigitTable_[static_cast<unsigned char>(c)];
}

bool Lexer::isHexDigit(char c) const {
    return c < 128 && isHexDigitTable_[static_cast<unsigned char>(c)];
}

bool Lexer::isBinaryDigit(char c) const {
    return c == '0' || c == '1';
}

bool Lexer::isOctalDigit(char c) const {
    return c >= '0' && c <= '7';
}

bool Lexer::isWhitespace(char c) const {
    return c < 128 && isWhitespaceTable_[static_cast<unsigned char>(c)];
}

bool Lexer::isNewline(char c) const {
    return c == '\n' || c == '\r';
}

bool Lexer::isQuote(char c) const {
    return c == '"' || c == '\'';
}

bool Lexer::isRawStringStart(char currentChar) const {
    return (currentChar == 'r' || currentChar == 'R') && peek() == '"';
}

bool Lexer::isUnicodeIdentifierStart(uint32_t codepoint) const {
    return (codepoint >= 'A' && codepoint <= 'Z') || (codepoint >= 'a' && codepoint <= 'z') || codepoint == '_';
}

bool Lexer::isUnicodeIdentifierContinuation(uint32_t codepoint) const {
    return (codepoint >= '0' && codepoint <= '9') ||
           (codepoint >= 'A' && codepoint <= 'Z') ||
           (codepoint >= 'a' && codepoint <= 'z') || codepoint == '_';
}

std::string Lexer::unescapeString(const std::string& str) {
    std::string result;
    for (size_t i = 0; i < str.length(); ++i) {
        if (str[i] == '\\' && i + 1 < str.length()) {
            ++i;
            switch (str[i]) {
                case 'n': result += '\n'; break;
                case 't': result += '\t'; break;
                case 'r': result += '\r'; break;
                case 'b': result += '\b'; break;
                case 'f': result += '\f'; break;
                case 'v': result += '\v'; break;
                case 'a': result += '\a'; break;
                case '\\': result += '\\'; break;
                case '\'': result += '\''; break;
                case '"': result += '"'; break;
                case '?': result += '?'; break;
                default: result += '\\'; result += str[i]; break;
            }
        } else {
            result += str[i];
        }
    }
    return result;
}

std::string Lexer::escapeString(const std::string& str) {
    std::string result;
    for (char c : str) {
        switch (c) {
            case '\n': result += "\\n"; break;
            case '\t': result += "\\t"; break;
            case '\r': result += "\\r"; break;
            case '\b': result += "\\b"; break;
            case '\f': result += "\\f"; break;
            case '\v': result += "\\v"; break;
            case '\a': result += "\\a"; break;
            case '\\': result += "\\\\"; break;
            case '\'': result += "\\'"; break;
            case '"': result += "\\\""; break;
            case '?': result += "\\?"; break;
            default: result += c; break;
        }
    }
    return result;
}

bool Lexer::isValidEscapeSequence(char c) const {
    return c == 'n' || c == 't' || c == 'r' || c == 'b' || c == 'f' ||
           c == 'v' || c == 'a' || c == '\\' || c == '\'' || c == '"' ||
           c == '?' || c == '0' || c == 'x' || c == 'u' || c == 'U';
}

void Lexer::skipToNextStatement() {
    while (!isAtEnd()) {
        char c = getCurrentChar();
        if (c == ';' || isNewline(c)) {
            advance();
            break;
        }
        advance();
    }
}

void Lexer::skipToToken(TokenTypes targetType) {
    while (!isAtEnd()) {
        Token token = peekToken();
        if (token.getType() == targetType || token.getType() == TokenTypes::EOI) {
            break;
        }
        getNextToken();
    }
}

bool Lexer::synchronize() {
    skipToNextStatement();
    return !isAtEnd();
}

void Lexer::skipToMatchingBracket(TokenTypes openBracket) {
    TokenTypes closeBracket;
    switch (openBracket) {
        case TokenTypes::LeftParen: closeBracket = TokenTypes::RightParen; break;
        case TokenTypes::LeftBrace: closeBracket = TokenTypes::RightBrace; break;
        case TokenTypes::LeftBracket: closeBracket = TokenTypes::RightBracket; break;
        default: return;
    }

    int nesting = 1;
    while (!isAtEnd() && nesting > 0) {
        Token token = getNextToken();
        if (token.getType() == openBracket) {
            nesting++;
        } else if (token.getType() == closeBracket) {
            nesting--;
        }
    }
}

bool Lexer::isValidIdentifier(const std::string& identifier) const {
    if (identifier.empty()) return false;
    if (!isIdentifierStart(identifier[0])) return false;
    for (size_t i = 1; i < identifier.length(); ++i) {
        if (!isIdentifierContinuation(identifier[i])) return false;
    }
    return !isReservedKeyword(identifier);
}

bool Lexer::isValidNumber(const std::string& number) const {
    return LexerUtils::isValidNumber(number);
}

bool Lexer::isValidStringLiteral(const std::string& literal) const {
    return literal.length() <= config_.maxStringLength;
}

bool Lexer::isReservedKeyword(const std::string& word) const {
    // Reserved-but-unused words (typeof, async, await, yield, ...) are lowercase, and `typeOf`,
    // `Await` etc. are ordinary identifiers. Lowercasing here made `function typeOf<T>()` fail with
    // "Invalid identifier". Real keywords (let, if, ...) are still matched case-insensitively by
    // keywordMap_ before an identifier ever gets this far.
    return reservedWords_.find(word) != reservedWords_.end();
}

void Lexer::cacheToken(const Token& token) {
    if (tokenCache_.size() <= cachePosition_) {
        tokenCache_.push_back(token);
    } else {
        tokenCache_[cachePosition_] = token;
    }
    cachePosition_++;
}

Token Lexer::getCachedToken(size_t offset) {
    if (offset < tokenCache_.size()) {
        return tokenCache_[offset];
    }
    return TokenFactory::createInvalid("", line_, column_, sourceFilePath_);
}

void Lexer::clearTokenCache() {
    tokenCache_.clear();
    cachePosition_ = 0;
}

void Lexer::debugPrintToken(const Token& token) const {
    console.debug(token.toDebugString());
}

void Lexer::debugPrintPosition() const {
    console.debug("Position: " + sourceFilePath_ + ":" + std::to_string(line_) + ":" + std::to_string(column_));
}

void Lexer::updateStatistics(const Token& token) {
    stats_.totalTokens++;
    stats_.tokenFrequency[token.getType()]++;
    if (token.getType() == TokenTypes::Newline) {
        stats_.totalLines++;
    }
}

bool Lexer::isAtEnd() const {
    return currentPosition_ >= source_.length();
}

double Lexer::getProgress() const {
    if (source_.empty()) return 1.0;
    return static_cast<double>(currentPosition_) / source_.length();
}

void Lexer::reset() {
    currentPosition_ = 0;
    line_ = 1;
    column_ = 1;
    pendingNewlineToken_ = std::nullopt;
    errors_.clear();
    tokenCache_.clear();
    cachePosition_ = 0;
    stats_ = LexerStats();
    stats_.totalCharacters = source_.length();
    docLines_.clear();
    moduleDocLines_.clear();
    templateBraceDepth_.clear();
}

void Lexer::seekTo(size_t position) {
    if (position >= source_.length()) {
        currentPosition_ = source_.length();
        return;
    }
    currentPosition_ = position;
    line_ = 1;
    column_ = 1;
    for (size_t i = 0; i < position; ++i) {
        if (source_[i] == '\r' && i + 1 < source_.length() && source_[i + 1] == '\n') {
            continue; // counted when we reach the \n
        }
        if (isNewline(source_[i])) {
            line_++;
            column_ = 1;
        } else {
            column_++;
        }
    }
}

void Lexer::seekToLine(size_t line) {
    reset();
    while (line_ < line && !isAtEnd()) {
        advance(); // advance() maintains line_/column_
    }
}

LexerIterator::LexerIterator(Lexer& lexer, bool atEnd)
    : lexer_(&lexer), atEnd_(atEnd) {
    if (!atEnd_) {
        currentToken_ = lexer_->getNextToken();
    }
}

Token LexerIterator::operator*() {
    return currentToken_;
}

LexerIterator& LexerIterator::operator++() {
    if (!atEnd_) {
        currentToken_ = lexer_->getNextToken();
        if (currentToken_.getType() == TokenTypes::EOI) {
            atEnd_ = true;
        }
    }
    return *this;
}

LexerIterator LexerIterator::operator++(int) {
    LexerIterator tmp = *this;
    ++(*this);
    return tmp;
}

bool LexerIterator::operator==(const LexerIterator& other) const {
    return lexer_ == other.lexer_ && atEnd_ == other.atEnd_;
}

bool LexerIterator::operator!=(const LexerIterator& other) const {
    return !(*this == other);
}

namespace LexerUtils {

std::string toLowerCaseString(const std::string& str) {
    std::string result = str;
    std::transform(result.begin(), result.end(), result.begin(), [](unsigned char c) { return std::tolower(c); });
    return result;
}

double parseFloat(const std::string& str) {
    try {
        size_t pos;
        double result = std::stod(str, &pos);
        if (pos != str.size()) {
            throw std::invalid_argument("Invalid float format: " + str);
        }
        return result;
    } catch (const std::exception& e) {
        throw std::invalid_argument("Failed to parse float: " + str);
    }
}

int64_t parseInteger(const std::string& str, int base) {
    if (base != 0 && (base < 2 || base > 36)) {
        throw std::invalid_argument("Base must be 0 or between 2 and 36");
    }

    try {
        size_t pos = 0;
        int64_t result = std::stoll(str, &pos, base);
        if (pos != str.size()) {
            throw std::invalid_argument("Invalid integer format: " + str);
        }
        return result;
    } catch (const std::invalid_argument& e) {
        throw std::invalid_argument("Failed to parse integer '" + str + "': " + e.what());
    } catch (const std::out_of_range& e) {
        throw std::out_of_range("Integer out of range for '" + str + "': " + e.what());
    }
}

std::u32string utf8ToUtf32(const std::string& str) {
    // Simplified implementation; consider using a library like utf8cpp for robust UTF-8 to UTF-32 conversion
    std::u32string result;
    for (size_t i = 0; i < str.size(); ++i) {
        uint32_t codepoint = static_cast<unsigned char>(str[i]);
        if (codepoint <= 0x7F) {
            result.push_back(codepoint);
        } else {
            // Handle multi-byte UTF-8 sequences (placeholder)
            result.push_back('?');
        }
    }
    return result;
}

bool isValidNumber(const std::string& str) {
    if (str.empty()) return false;
    std::regex numberRegex("^-?(0[xX][0-9a-fA-F]+|0[bB][01]+|0[oO][0-7]+|[0-9]+)(\\.[0-9]+)?([eE][+-]?[0-9]+)?$");
    return std::regex_match(str, numberRegex);
}

std::string escapeString(const std::string& str) {
    std::string result;
    for (char c : str) {
        switch (c) {
            case '\n': result += "\\n"; break;
            case '\t': result += "\\t"; break;
            case '\r': result += "\\r"; break;
            case '\b': result += "\\b"; break;
            case '\f': result += "\\f"; break;
            case '\v': result += "\\v"; break;
            case '\a': result += "\\a"; break;
            case '\\': result += "\\\\"; break;
            case '\'': result += "\\'"; break;
            case '"': result += "\\\""; break;
            case '?': result += "\\?"; break;
            default: result += c; break;
        }
    }
    return result;
}

std::string unescapeString(const std::string& str) {
    std::string result;
    for (size_t i = 0; i < str.length(); ++i) {
        if (str[i] == '\\' && i + 1 < str.length()) {
            ++i;
            switch (str[i]) {
                case 'n': result += '\n'; break;
                case 't': result += '\t'; break;
                case 'r': result += '\r'; break;
                case 'b': result += '\b'; break;
                case 'f': result += '\f'; break;
                case 'v': result += '\v'; break;
                case 'a': result += '\a'; break;
                case '\\': result += '\\'; break;
                case '\'': result += '\''; break;
                case '"': result += '"'; break;
                case '?': result += '?'; break;
                default: result += '\\'; result += str[i]; break;
            }
        } else {
            result += str[i];
        }
    }
    return result;
}

bool isWhitespace(char c) {
    return c == ' ' || c == '\t' || c == '\n' || c == '\r';
}

bool isNewline(char c) {
    return c == '\n' || c == '\r';
}

bool isIdentifierChar(char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_';
}

bool isDigitChar(char c) {
    return c >= '0' && c <= '9';
}

bool isHexDigitChar(char c) {
    return (c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F');
}

bool isBinaryDigitChar(char c) {
    return c == '0' || c == '1';
}

bool isOctalDigitChar(char c) {
    return c >= '0' && c <= '7';
}

bool isValidStringEscape(char c) {
    return c == 'n' || c == 't' || c == 'r' || c == 'b' || c == 'f' ||
           c == 'v' || c == 'a' || c == '\\' || c == '\'' || c == '"' ||
           c == '?' || c == '0' || c == 'x' || c == 'u' || c == 'U';
}

bool isValidIntegerSuffix(const std::string& suffix) {
    return suffix.empty() || suffix == "u" || suffix == "l" || suffix == "ul" ||
           suffix == "ll" || suffix == "ull";
}

bool isValidFloatSuffix(const std::string& suffix) {
    return suffix.empty() || suffix == "f" || suffix == "l";
}

bool isValidIdentifierName(const std::string& name) {
    if (name.empty()) return false;
    if (!isIdentifierChar(name[0]) || isDigitChar(name[0])) return false;
    for (char c : name) {
        if (!isIdentifierChar(c)) return false;
    }
    return true;
}

bool isReservedKeyword(const std::string& word) {
    static const std::unordered_set<std::string> reserved = {
        "if", "else", "while", "for", "function", "fn", "let", "var",
        "const", "true", "false", "null", "nullptr", "return", "break",
        "continue", "struct", "class", "enum", "namespace", "using",
        "public", "private", "protected", "static", "virtual", "override",
        "final", "extern", "intrinsic", "volatile", "new", "delete",
        "this", "super", "extends", "implements", "import", "export",
        "module", "async", "await", "yield", "typeof", "instanceof"
    };
    return reserved.find(word) != reserved.end();
}

bool isValidUTF8(const std::string& str) {
    // Simplified; consider using utf8cpp for robust validation
    return !str.empty();
}

std::string utf32ToUtf8(const std::u32string& str) {
    // Simplified; consider using utf8cpp
    std::string result;
    for (char32_t c : str) {
        if (c <= 0x7F) {
            result += static_cast<char>(c);
        } else {
            result += '?';
        }
    }
    return result;
}

uint32_t getUnicodeCategory(uint32_t codepoint) {
    // Placeholder; implement proper Unicode category lookup if needed
    return 0;
}

std::string getFileExtension(const std::string& path) {
    size_t pos = path.find_last_of('.');
    return pos != std::string::npos ? path.substr(pos) : "";
}

std::string getFileName(const std::string& path) {
    size_t pos = path.find_last_of("/\\");
    return pos != std::string::npos ? path.substr(pos + 1) : path;
}

std::string getDirectory(const std::string& path) {
    size_t pos = path.find_last_of("/\\");
    return pos != std::string::npos ? path.substr(0, pos) : "";
}

bool isSourceFile(const std::string& path) {
    std::string ext = getFileExtension(path);
    return ext == ".oms" || ext == ".os" || ext == ".omniscript";
}

size_t hashString(const std::string& str) {
    return std::hash<std::string>{}(str);
}

bool stringEquals(const std::string& a, const std::string& b) {
    return a == b;
}

int stringCompare(const std::string& a, const std::string& b) {
    return a.compare(b);
}

} // namespace LexerUtils

} // namespace Omniscript