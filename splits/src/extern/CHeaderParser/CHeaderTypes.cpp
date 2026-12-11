#include "CHeaderParserInternal.h"

namespace Omniscript {

namespace extern_support {

// =============================================================================
// Type parsing
// =============================================================================
CType CHeaderParser::parseType(bool /*allowAuto*/) {
    CType t;
    bool seenBase = false;

    while (!eof()) {
        skipWhitespace();
        if (eof()) break;

        // Skip __attribute__((...)) / __declspec(...)
        if (peek() == '_' && peek(1) == '_') {
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if (kw == "__attribute__" || kw == "__declspec" ||
                kw == "__cdecl" || kw == "__stdcall" || kw == "__fastcall" ||
                kw == "__thiscall" || kw == "__forceinline" || kw == "__volatile__") {
                skipWhitespace();
                if (peek() == '(') skipBalanced('(', ')');
                continue;
            }
            m_pos = save;
        }

        // Qualify keywords that are part of the type
        if (!seenBase) {
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if (kw.empty()) break;

            if (isTypeQualifier(kw)) { t.qualifiers.push_back(kw); continue; }

            if (kw == "struct" || kw == "class" || kw == "union" || kw == "enum") {
                t.base = kw;
                skipWhitespace();
                // optional "class" sub-keyword for enum
                if (kw == "enum" && (peek() == 'c' || peek() == 's')) {
                    std::size_t s2 = m_pos;
                    std::string sub = readIdentifier();
                    if (sub == "class" || sub == "struct") { t.base += ' '; t.base += sub; skipWhitespace(); }
                    else m_pos = s2;
                }
                if (!eof() && isIdentStart(peek())) {
                    t.base += ' ';
                    t.base += readScopedName();
                }
                seenBase = true;
                break;
            }

            if (isStorageClass(kw) || isFunctionSpecifier(kw)) continue; // skip, handled by caller

            if (isBuiltinType(kw)) {
                if (t.base.empty()) t.base = kw;
                else { t.base += ' '; t.base += kw; } // e.g. "long long", "unsigned int"
                seenBase = true;
                // continue to allow "long long", "unsigned long", etc.
                continue;
            }

            // 'unsigned x;' / 'signed y' -> implicit int
            if (t.base.empty()) {
                bool sgn = false;
                for (const auto& q : t.qualifiers)
                    if (q == "unsigned" || q == "signed" || q == "__signed__") sgn = true;
                if (sgn) { m_pos = save; t.base = "int"; seenBase = true; break; }
            }

            // Identifier (typedef / class name / scoped name)
            // Put back and use readScopedName to capture "std::vector<int>" etc.
            m_pos = save;
            std::string name = readScopedName();
            if (name.empty()) break;
            t.base = name;
            seenBase = true;
            break;
        }

        // Already have a base — check for additional type keyword combinations
        // (long long, unsigned long, etc.)
        {
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if (!kw.empty() && isBuiltinType(kw)) {
                // e.g. "long" + "long", "long" + "int"
                t.base += ' '; t.base += kw;
                continue;
            }
            // qualifier after the base: 'long unsigned int', 'char const *'
            if (!kw.empty() && isTypeQualifier(kw)) { t.qualifiers.push_back(kw); continue; }
            m_pos = save;
            break;
        }
    }

    // bare 'unsigned' / 'signed' (e.g. a parameter '(unsigned)')
    if (t.base.empty()) {
        for (const auto& q : t.qualifiers)
            if (q == "unsigned" || q == "signed" || q == "__signed__") { t.base = "int"; break; }
    }

    return t;
}

void CHeaderParser::parseDeclarator(CType& base, std::string& outName) {
    skipWhitespace();
    // Consume pointers and references
    while (!eof()) {
        if (peek() == '*') {
            consume(); ++base.pointers; skipWhitespace();
            // const after * (e.g. char * const)
            if (matchKw("const")) { base.isConstPtr = true; skipWhitespace(); }
            continue;
        }
        if (peek() == '&' && peek(1) == '&') {
            consume(); consume(); base.isRvalRef = true; skipWhitespace(); break;
        }
        if (peek() == '&') {
            consume(); base.isRef = true; skipWhitespace(); break;
        }
        break;
    }

    // Name (possibly skipped for anonymous / abstract declarators)
    if (!eof() && isIdentStart(peek())) {
        outName = readIdentifier();
    }

    skipWhitespace();

    // Array suffix
    while (!eof() && peek() == '[') {
        consume();
        base.isArray = true;
        base.arraySize = captureExpr("]");
        if (!eof() && peek() == ']') consume();
        skipWhitespace();
    }
}

// =============================================================================
// Parameter list
// =============================================================================
CParam CHeaderParser::parseParam() {
    CParam p;
    skipWhitespace();
    if (peek() == '.' && peek(1) == '.' && peek(2) == '.') {
        p.isVarArg = true; consume(); consume(); consume();
        return p;
    }
    p.type = parseType();
    // Function-pointer parameter: type (*name)(params)
    if (p.type.base.empty() || peek() == '(') {
        // try as function pointer: already consumed nothing useful
    }
    parseDeclarator(p.type, p.name);

    skipWhitespace();
    // Default argument
    if (peek() == '=') {
        consume();
        skipWhitespace();
        p.defaultValue = captureExpr(",)");
    }
    return p;
}

std::vector<CParam> CHeaderParser::parseParamList(bool& isVariadic) {
    std::vector<CParam> params;
    skipWhitespace();
    if (peek() == ')') return params; // ()

    // (void) -> empty params
    {
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if (kw == "void") {
            skipWhitespace();
            if (peek() == ')') return params;
        }
        m_pos = save;
    }

    while (!eof() && peek() != ')') {
        skipWhitespace();
        if (peek() == ')') break;

        CParam p = parseParam();
        if (p.isVarArg) { isVariadic = true; params.push_back(std::move(p)); break; }
        params.push_back(std::move(p));

        skipWhitespace();
        if (peek() == ',') { consume(); skipWhitespace(); }
        else break;
    }
    return params;
}

// =============================================================================
// Trailing function qualifiers: const noexcept override = 0 = delete = default
// =============================================================================
void CHeaderParser::parseTrailingFnQualifiers(CFunctionDecl& fn) {
    while (!eof()) {
        skipWhitespace();
        if (matchKw("const"))    { fn.isConst    = true; continue; }
        if (matchKw("noexcept")) { fn.isNoexcept = true; skipWhitespace(); if (peek()=='(') skipBalanced('(',')'); continue; }
        if (matchKw("override")) { fn.isOverride = true; continue; }
        if (matchKw("final"))    { continue; }
        if (matchKw("throw"))    { skipWhitespace(); if (peek()=='(') skipBalanced('(',')'); continue; }
        if (peek() == '-' && peek(1) == '>') {
            // trailing return type: -> Type
            consume(); consume();
            skipWhitespace();
            fn.returnType = parseType();
            std::string dummy;
            parseDeclarator(fn.returnType, dummy);
            continue;
        }
        if (peek() == '=') {
            consume();
            skipWhitespace();
            if (matchKw("0"))       { fn.isPureVirtual = true; break; }
            if (matchKw("delete"))  { /* deleted fn */ break; }
            if (matchKw("default")) { /* defaulted fn */ break; }
            break;
        }
        break;
    }
}

}

}
