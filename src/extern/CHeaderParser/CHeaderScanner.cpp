#include "CHeaderParserInternal.h"

namespace Omniscript {

namespace extern_support {

// =============================================================================
// Construction
// =============================================================================
CHeaderParser::CHeaderParser(std::string source, std::string filePath)
    : m_src(std::move(source)), m_filePath(std::move(filePath)) {}

void CHeaderParser::addDefine(const std::string& name, const std::string& value) {
    m_defines.emplace_back(name, value);
}

// =============================================================================
// Low-level helpers
// =============================================================================
bool  CHeaderParser::eof()           const { return m_pos >= m_src.size(); }

bool  CHeaderParser::isIdentStart(char c) const { return std::isalpha((unsigned char)c) || c == '_'; }

bool  CHeaderParser::isIdentCont (char c) const { return std::isalnum((unsigned char)c) || c == '_'; }

char CHeaderParser::peek(int off) const {
    auto idx = m_pos + (std::size_t)off;
    return idx < m_src.size() ? m_src[idx] : '\0';
}

char CHeaderParser::consume() {
    char c = m_src[m_pos++];
    if (c == '\n') { ++m_line; m_col = 1; }
    else           { ++m_col; }
    return c;
}

void CHeaderParser::skipLineComment()  { while (!eof() && peek() != '\n') consume(); }

void CHeaderParser::skipBlockComment() {
    while (!eof()) {
        if (peek() == '*' && peek(1) == '/') { consume(); consume(); return; }
        consume();
    }
}

void CHeaderParser::skipWhitespace() {
    while (!eof()) {
        char c = peek();
        if (std::isspace((unsigned char)c)) { consume(); continue; }
        if (c == '/' && peek(1) == '/') { consume(); consume(); skipLineComment(); continue; }
        if (c == '/' && peek(1) == '*') { consume(); consume(); skipBlockComment(); continue; }
        break;
    }
}

bool CHeaderParser::skipPreprocessor() {
    if (peek() != '#') return false;
    consume();
    while (!eof()) {
        if (peek() == '\\' && peek(1) == '\n') { consume(); consume(); continue; }
        if (peek() == '\n') break;
        // skip string literals inside macros (rudimentary)
        if (peek() == '"') { consume(); while (!eof() && peek() != '"' && peek() != '\n') consume(); if (!eof() && peek() == '"') consume(); continue; }
        consume();
    }
    return true;
}

bool CHeaderParser::matchKw(const char* kw) {
    const std::size_t len = std::char_traits<char>::length(kw);
    if (m_pos + len > m_src.size()) return false;
    if (m_src.compare(m_pos, len, kw) != 0) return false;
    // Must be followed by a non-ident char (word boundary)
    char after = (m_pos + len < m_src.size()) ? m_src[m_pos + len] : '\0';
    if (isIdentCont(after)) return false;
    m_pos += len; m_col += (int)len;
    return true;
}

bool CHeaderParser::matchStr(const char* s) {
    const std::size_t len = std::char_traits<char>::length(s);
    if (m_pos + len > m_src.size()) return false;
    if (m_src.compare(m_pos, len, s) != 0) return false;
    m_pos += len; m_col += (int)len;
    return true;
}

std::string CHeaderParser::readIdentifier() {
    std::string id;
    if (eof() || !isIdentStart(peek())) return id;
    while (!eof() && isIdentCont(peek())) id += consume();
    return id;
}

std::string CHeaderParser::readScopedName() {
    std::string name = readIdentifier();
    if (name.empty()) return name;
    while (!eof()) {
        if (peek() == ':' && peek(1) == ':') {
            name += "::"; consume(); consume();
            skipWhitespace();
            name += readIdentifier();
        } else if (peek() == '<') {
            // Capture template args as part of type name: std::vector<int>
            std::string args;
            int depth = 0;
            std::size_t save = m_pos;
            bool ok = true;
            do {
                if (eof()) { ok = false; break; }
                char c = consume();
                args += c;
                if (c == '<') ++depth;
                else if (c == '>') { --depth; if (depth == 0) break; }
                else if (c == ';') { ok = false; break; }
            } while (depth > 0);
            if (ok) name += args;
            else { m_pos = save; break; }
        } else break;
    }
    return name;
}

std::string CHeaderParser::readStringLiteral() {
    if (peek() != '"') return {};
    consume();
    std::string s;
    while (!eof() && peek() != '"') {
        if (peek() == '\\') { consume(); if (!eof()) consume(); continue; }
        s += consume();
    }
    if (!eof()) consume();
    return s;
}

bool CHeaderParser::skipBalanced(char open, char close) {
    if (peek() != open) return false;
    consume();
    int depth = 1;
    while (!eof() && depth > 0) {
        char c = consume();
        if (c == open)  ++depth;
        if (c == close) --depth;
        if (c == '"') {
            while (!eof() && peek() != '"') {
                if (peek() == '\\') consume();
                consume();
            }
            if (!eof()) consume();
        }
        if (c == '/' && peek() == '/') { skipLineComment(); }
        if (c == '/' && peek() == '*') { consume(); skipBlockComment(); }
    }
    return true;
}

bool CHeaderParser::skipTemplateArgs() {
    if (peek() != '<') return false;
    int depth = 0;
    while (!eof()) {
        char c = consume();
        if (c == '<') ++depth;
        if (c == '>') { --depth; if (depth == 0) return true; }
        if (c == ';') return false; // malformed
    }
    return false;
}

std::string CHeaderParser::captureExpr(const char* sentinels) {
    std::string out;
    int parenDepth = 0, braceDepth = 0, bracketDepth = 0, angleDepth = 0;
    while (!eof()) {
        char c = peek();
        // Check sentinel only at depth 0
        if (parenDepth == 0 && braceDepth == 0 && bracketDepth == 0) {
            bool isSent = false;
            for (const char* p = sentinels; *p; ++p) if (c == *p) { isSent = true; break; }
            if (isSent) break;
        }
        consume();
        out += c;
        if      (c == '(') ++parenDepth;
        else if (c == ')') --parenDepth;
        else if (c == '{') ++braceDepth;
        else if (c == '}') --braceDepth;
        else if (c == '[') ++bracketDepth;
        else if (c == ']') --bracketDepth;
        // String literal inside expression
        else if (c == '"') {
            while (!eof() && peek() != '"') {
                if (peek() == '\\') { out += consume(); }
                out += consume();
            }
            if (!eof()) { out += consume(); } // closing "
        }
    }
    // Trim whitespace from captured expression
    while (!out.empty() && std::isspace((unsigned char)out.back())) out.pop_back();
    return out;
}

void CHeaderParser::emitError(CHeaderResult& result, const std::string& msg) {
    std::ostringstream os;
    os << m_filePath << ':' << m_line << ':' << m_col << ": " << msg;
    result.errors.push_back(os.str());
}

std::string CHeaderParser::joinNs(const std::string& a, const std::string& b) const {
    if (a.empty()) return b;
    if (b.empty()) return a;
    return a + "::" + b;
}

// =============================================================================
// Attributes / tag lookahead / typedef declarators
// =============================================================================
void CHeaderParser::skipAttributes() {
    for (;;) {
        skipWhitespace();
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if (kw == "__attribute__" || kw == "__declspec" || kw == "alignas" || kw == "_Alignas") {
            skipWhitespace();
            if (peek() == '(') skipBalanced('(', ')');
            continue;
        }
        m_pos = save;
        break;
    }
}

bool CHeaderParser::looksLikeTagDefinition() {
    const std::size_t sp = m_pos;
    const int sl = m_line, sc = m_col;

    skipWhitespace();
    skipAttributes();
    {   // enum class / enum struct
        std::size_t s2 = m_pos;
        std::string k = readIdentifier();
        if (k == "class" || k == "struct") skipWhitespace(); else m_pos = s2;
    }
    skipAttributes();
    if (isIdentStart(peek())) readIdentifier();
    skipWhitespace();
    const bool def = peek() == '{' || peek() == ':' || peek() == ';' || peek() == '<';

    m_pos = sp; m_line = sl; m_col = sc;
    return def;
}

void CHeaderParser::parseTypedefDeclarators(CHeaderResult& result,
                                            const std::string& ns,
                                            const std::string& underlying) {
    while (true) {
        skipWhitespace();
        CType t;
        t.base = underlying;
        std::string alias;
        parseDeclarator(t, alias);
        skipWhitespace();
        if (!alias.empty()) {
            CTypedef td;
            td.ns = ns;
            td.alias = alias;
            td.underlyingType = t;
            result.typedefs.push_back(std::move(td));
        }
        if (peek() == ',') { consume(); continue; }
        break;
    }
    while (!eof() && peek() != ';' && peek() != '}') consume();
    if (peek() == ';') consume();
}

// =============================================================================
// Keyword classification
// =============================================================================
bool CHeaderParser::isTypeQualifier(const std::string& w) const {
    static const char* kw[] = { "const","volatile","restrict","__restrict","__restrict__",
                                 "signed","unsigned","__signed__", nullptr };
    for (int i = 0; kw[i]; ++i) if (w == kw[i]) return true;
    return false;
}

bool CHeaderParser::isStorageClass(const std::string& w) const {
    static const char* kw[] = { "static","extern","inline","__inline","__inline__",
                                 "register","auto","thread_local","_Thread_local",
                                 "constexpr","consteval","constinit","__declspec",
                                 "__attribute__","__cdecl","__stdcall","__fastcall",
                                 "__thiscall","__forceinline","__volatile__", nullptr };
    for (int i = 0; kw[i]; ++i) if (w == kw[i]) return true;
    return false;
}

bool CHeaderParser::isBuiltinType(const std::string& w) const {
    static const char* kw[] = {
        "void","char","short","int","long","float","double",
        "__int8","__int16","__int32","__int64",
        "int8_t","int16_t","int32_t","int64_t",
        "uint8_t","uint16_t","uint32_t","uint64_t",
        "size_t","ptrdiff_t","intptr_t","uintptr_t","ssize_t",
        "bool","_Bool","wchar_t","char8_t","char16_t","char32_t",
        "nullptr_t","uchar","ushort","uint","ulong",
        nullptr
    };
    for (int i = 0; kw[i]; ++i) if (w == kw[i]) return true;
    return false;
}

bool CHeaderParser::isFunctionSpecifier(const std::string& w) const {
    // These appear before a return type in a function decl
    static const char* kw[] = { "virtual","explicit","friend","override",nullptr };
    for (int i = 0; kw[i]; ++i) if (w == kw[i]) return true;
    return false;
}

}

}
