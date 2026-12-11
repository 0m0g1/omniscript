#include "CHeaderParserInternal.h"

namespace Omniscript {

namespace extern_support {

// =============================================================================
// parseTemplate
// =============================================================================
void CHeaderParser::parseTemplate(CHeaderResult& result, const std::string& currentNs) {
    skipWhitespace();
    // Skip template parameter list
    if (peek() == '<') skipTemplateArgs();
    skipWhitespace();

    // Now parse whatever follows (class, function, variable decl)
    // We mark it as a template in tryParseDecl by flagging isTemplate
    // Simple approach: just parse it normally and set isTemplate on last added fn/struct
    std::size_t fnsBefore    = result.functions.size();
    std::size_t structsBefore= result.structs.size();

    tryParseDecl(result, currentNs, "", m_linkage);

    // Mark newly added declarations as templates
    for (std::size_t i = fnsBefore; i < result.functions.size(); ++i)
        result.functions[i].isTemplate = true;
    for (std::size_t i = structsBefore; i < result.structs.size(); ++i)
        result.structs[i].isTemplate = true;
}

// =============================================================================
// parseUsing
// =============================================================================
void CHeaderParser::parseUsing(CHeaderResult& result, const std::string& currentNs) {
    skipWhitespace();

    // 'using namespace Foo;' — skip
    {
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if (kw == "namespace") {
            while (!eof() && peek() != ';') consume();
            if (peek() == ';') consume();
            return;
        }
        m_pos = save;
    }

    // 'using Alias = Type;'
    std::string alias = readIdentifier();
    skipWhitespace();

    if (peek() == '=') {
        consume(); skipWhitespace();
        CType t = parseType();
        std::string dummy;
        parseDeclarator(t, dummy);
        CTypedef td;
        td.ns              = currentNs;
        td.alias           = alias;
        td.underlyingType  = t;
        td.isUsing         = true;
        result.typedefs.push_back(std::move(td));
    }
    // else 'using Base::member;' — skip
    while (!eof() && peek() != ';') consume();
    if (peek() == ';') consume();
}

// =============================================================================
// parseTypedef
// =============================================================================
void CHeaderParser::parseTypedef(CHeaderResult& result, const std::string& currentNs) {
    skipWhitespace();

    // typedef struct/union/enum
    {
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if (kw == "struct" || kw == "union") {
            m_inTypedef = true;
            parseClassOrStruct(result, currentNs, kw);
            m_inTypedef = false;
            return;
        }
        if (kw == "enum") {
            m_inTypedef = true;
            parseEnum(result, currentNs);
            m_inTypedef = false;
            return;
        }
        m_pos = save;
    }

    CType t = parseType();
    skipWhitespace();

    // leading '*' of the return type of a function-pointer typedef: char* (*cb)(void)
    {
        CType probe = t;
        std::string n0;
        const std::size_t savePos = m_pos;
        parseDeclarator(probe, n0);
        skipWhitespace();
        if (n0.empty() && peek() == '(') t = probe; else m_pos = savePos;
        skipWhitespace();
    }

    // Function pointer typedef: typedef void (*Callback)(int, char*);
    if (peek() == '(') {
        consume(); skipWhitespace();
        if (isIdentStart(peek())) {                  // calling convention: (__stdcall *cb)
            std::size_t s3 = m_pos; readIdentifier(); skipWhitespace();
            if (peek() != '*') m_pos = s3;
        }
        if (peek() == '*') consume(); // '*'
        skipWhitespace();
        std::string alias = readIdentifier();
        skipWhitespace();
        if (peek() == ')') consume();
        skipWhitespace();
        bool isVar = false;
        std::string sig;
        if (peek() == '(') {
            consume();
            auto ps = parseParamList(isVar);
            skipWhitespace();
            if (peek() == ')') consume();
            sig = "(";
            for (std::size_t i = 0; i < ps.size(); ++i) {
                if (i) sig += ", ";
                sig += ps[i].isVarArg ? std::string("...") : ps[i].type.toString();
            }
            sig += ")";
        }
        if (!alias.empty()) {
            CTypedef td;
            td.ns   = currentNs;
            td.alias= alias;
            t.base += "(*)" + sig; // mark as fn ptr (+ signature for comments)
            td.underlyingType = t;
            result.typedefs.push_back(std::move(td));
        }
        while (!eof() && peek() != ';') consume();
        if (peek() == ';') consume();
        return;
    }

    // typedef Type Alias;
    std::string alias;
    parseDeclarator(t, alias);
    if (!alias.empty()) {
        CTypedef td; td.ns = currentNs; td.alias = alias; td.underlyingType = t;
        result.typedefs.push_back(std::move(td));
    }
    if (peek() == ';') consume();
}

// =============================================================================
// parseNamespace
// =============================================================================
void CHeaderParser::parseNamespace(CHeaderResult& result, const std::string& parentNs) {
    skipWhitespace();
    std::string nsName;

    // Anonymous namespace
    if (peek() == '{') {
        nsName = "";
    } else if (isIdentStart(peek())) {
        nsName = readIdentifier();
        skipWhitespace();
        // Nested: namespace A::B (C++17)
        while (peek() == ':' && peek(1) == ':') {
            consume(); consume(); skipWhitespace();
            nsName += "::";
            nsName += readIdentifier();
            skipWhitespace();
        }
        // namespace alias: namespace X = Y::Z;
        if (peek() == '=') {
            while (!eof() && peek() != ';') consume();
            if (peek() == ';') consume();
            return;
        }
    }

    if (peek() != '{') {
        // malformed
        while (!eof() && peek() != '}' && peek() != ';') consume();
        return;
    }
    consume(); // '{'

    const std::string fullNs = joinNs(parentNs, nsName);
    parseScope(result, fullNs, "", m_linkage, '}');

    if (!eof() && peek() == '}') consume();
}

// =============================================================================
// parseExternSpec  — extern "C" { } or extern "C++" { }
// =============================================================================
void CHeaderParser::parseExternSpec(CHeaderResult& result,
                                    const std::string& currentNs,
                                    const std::string& currentClass) {
    skipWhitespace();
    if (peek() != '"') return;
    std::string lang = readStringLiteral();
    Linkage lnk = (lang == "C") ? Linkage::C : Linkage::Cpp;

    // Save and update m_linkage so nested methods that read it are consistent
    const Linkage savedLinkage = m_linkage;
    m_linkage = lnk;

    skipWhitespace();
    if (peek() == '{') {
        consume();
        parseScope(result, currentNs, currentClass, lnk, '}');
        if (!eof() && peek() == '}') consume();
    } else {
        // single declaration
        tryParseDecl(result, currentNs, currentClass, lnk);
    }

    m_linkage = savedLinkage;
}

// =============================================================================
// tryParseDecl  — try to parse one declaration at current position
// =============================================================================
bool CHeaderParser::tryParseDecl(CHeaderResult& result,
                                  const std::string& currentNs,
                                  const std::string& currentClass,
                                  Linkage linkage) {
    skipWhitespace();
    if (eof()) return false;

    if (peek() == '#') { skipPreprocessor(); return true; }
    if (peek() == ';') { consume(); return true; }

    // Collect leading specifiers (before knowing what kind of decl this is)
    bool isStatic    = false;
    bool isExtern    = false;
    bool isInline    = false;
    bool isVirtual   = false;
    bool isConstexpr = false;
    bool isConst     = false; // leading const (before type)
    bool isVolatile  = false;

    // ---- dispatch on leading keyword ----
    {
        std::size_t save = m_pos;
        std::string kw = readIdentifier();

        if (kw == "namespace") { parseNamespace(result, currentNs); return true; }
        if (kw == "extern") {
            skipWhitespace();
            if (peek() == '"') { parseExternSpec(result, currentNs, currentClass); return true; }
            // 'extern int x;' -> falls through; the specifier loop below sets isExtern
        }
        if ((kw == "struct" || kw == "class") && looksLikeTagDefinition()) { parseClassOrStruct(result, currentNs, kw); return true; }
        if (kw == "union" && looksLikeTagDefinition()) { parseClassOrStruct(result, currentNs, "union"); return true; }
        if (kw == "enum"  && looksLikeTagDefinition()) { parseEnum(result, currentNs); return true; }
        if (kw == "template")  { parseTemplate(result, currentNs); return true; }
        if (kw == "using")     { parseUsing(result, currentNs); return true; }
        if (kw == "typedef")   { parseTypedef(result, currentNs); return true; }

        if (kw == "static")    { isStatic    = true; }
        else if (kw == "inline" || kw == "__inline__") { isInline = true; }
        else if (kw == "virtual")   { isVirtual   = true; }
        else if (kw == "constexpr") { isConstexpr = true; }
        else if (kw == "const")     { isConst     = true; }
        else if (kw == "volatile")  { isVolatile  = true; }
        else { m_pos = save; } // not a recognised keyword — fall through to type parsing
    }
    (void)isVolatile;

    // Consume additional leading specifiers in any order
    bool keepGoing = true;
    while (keepGoing) {
        skipWhitespace();
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if      (kw == "static")    isStatic    = true;
        else if (kw == "inline" || kw == "__inline__") isInline = true;
        else if (kw == "virtual")   isVirtual   = true;
        else if (kw == "constexpr") isConstexpr = true;
        else if (kw == "const")     isConst     = true;
        else if (kw == "extern")    isExtern    = true;
        else if (kw == "explicit")  { /* eat */ }
        else if (kw == "__declspec" || kw == "__attribute__") {
            skipWhitespace(); if (peek()=='(') skipBalanced('(',')');
        }
        else { m_pos = save; keepGoing = false; }
    }

    skipWhitespace();

    // Operator at top level (rare, but possible)
    if (matchKw("operator")) {
        skipWhitespace();
        std::string opSym;
        while (!eof() && peek() != '(' && !std::isspace((unsigned char)peek()))
            opSym += consume();
        if (peek() == '(') {
            consume();
            bool isVar = false;
            CFunctionDecl fn;
            fn.ns         = currentNs;
            fn.classOwner = currentClass;
            fn.name       = "operator" + opSym;
            fn.isOperator = true;
            fn.linkage    = linkage;
            fn.params     = parseParamList(isVar);
            fn.isVariadic = isVar;
            if (peek()==')') consume();
            parseTrailingFnQualifiers(fn);
            if (peek()=='{') skipBalanced('{','}');
            else if (peek()==';') consume();
            result.functions.push_back(std::move(fn));
        }
        return true;
    }

    CType baseType = parseType();
    if (isConst) baseType.qualifiers.push_back("const");

    if (baseType.base.empty()) {
        // Couldn't parse anything useful — skip to next ';' or '}'
        while (!eof() && peek() != ';' && peek() != '}') consume();
        if (peek() == ';') consume();
        return true;
    }

    skipWhitespace();

    // Possibly another 'operator' keyword after the return type
    if (matchKw("operator")) {
        skipWhitespace();
        std::string opSym;
        while (!eof() && peek() != '(' && !std::isspace((unsigned char)peek()))
            opSym += consume();
        if (peek() == '(') {
            consume();
            bool isVar = false;
            CFunctionDecl fn;
            fn.ns         = currentNs;
            fn.classOwner = currentClass;
            fn.name       = "operator" + opSym;
            fn.returnType = baseType;
            fn.isOperator = true;
            fn.isStatic   = isStatic;
            fn.isInline   = isInline;
            fn.isConstexpr= isConstexpr;
            fn.linkage    = linkage;
            fn.params     = parseParamList(isVar);
            fn.isVariadic = isVar;
            if (peek()==')') consume();
            parseTrailingFnQualifiers(fn);
            if (peek()=='{') skipBalanced('{','}');
            else if (peek()==';') consume();
            result.functions.push_back(std::move(fn));
        }
        return true;
    }

    // Parse declarator(s) — there may be multiple: int a, *b, c[4];
    bool first = true;
    while (true) {
        if (!first) {
            skipWhitespace();
            if (peek() != ',') break;
            consume(); skipWhitespace();
        }
        first = false;

        CType declType = baseType;
        std::string name;
        parseDeclarator(declType, name);
        skipWhitespace();

        // Function pointer declarator: type (*name)(params)
        if (name.empty() && peek() == '(') {
            std::size_t save = m_pos;
            consume(); skipWhitespace();
            if (peek() == '*') {
                consume(); skipWhitespace();
                name = readIdentifier(); skipWhitespace();
                if (peek() == ')') consume(); skipWhitespace();
                // This is a function pointer variable, not a function decl.
                // Fall through to variable handling below.
            } else {
                m_pos = save;
            }
        }

        if (!eof() && peek() == '(') {
            consume(); // consume '('
            bool isVar = false;
            auto params = parseParamList(isVar);
            skipWhitespace();
            if (peek() == ')') consume();
            skipWhitespace();

            // __attribute__((...)) after params
            while (!eof() && peek() == '_' && peek(1) == '_') {
                std::size_t save = m_pos;
                std::string kw2 = readIdentifier();
                if (kw2 == "__attribute__" || kw2 == "__declspec") {
                    skipWhitespace(); if (peek()=='(') skipBalanced('(',')');
                } else { m_pos = save; break; }
                skipWhitespace();
            }

            CFunctionDecl fn;
            fn.ns         = currentNs;
            fn.classOwner = currentClass;
            fn.name       = name;
            fn.returnType = declType;
            fn.params     = std::move(params);
            fn.isVariadic = isVar;
            fn.isStatic   = isStatic;
            fn.isVirtual  = isVirtual;
            fn.isInline   = isInline;
            fn.isConstexpr= isConstexpr;
            fn.linkage    = linkage;
            parseTrailingFnQualifiers(fn);

            skipWhitespace();
            if (peek() == '{') skipBalanced('{', '}'); // inline body
            else if (peek() == ';') consume();

            if (!name.empty()) result.functions.push_back(std::move(fn));
            return true; // function decl is never followed by another declarator
        }

        // Variable declaration
        CVarDecl v;
        v.ns         = currentNs;
        v.classOwner = currentClass;
        v.type       = declType;
        v.name       = name;
        v.isExtern   = isExtern;
        v.isStatic   = isStatic;
        v.isInline   = isInline;
        v.isConstexpr= isConstexpr;
        v.isConst    = isConst ||
                       std::find(declType.qualifiers.begin(), declType.qualifiers.end(), "const")
                           != declType.qualifiers.end();

        // Default value / initializer
        skipWhitespace();
        if (peek() == '=') {
            consume(); skipWhitespace();
            v.defaultValue = captureExpr(",;");
        }
        // Skip brace initializer
        if (peek() == '{') { skipBalanced('{', '}'); }

        if (!v.name.empty()) result.variables.push_back(std::move(v));

        skipWhitespace();
        if (peek() == ',') continue; // another declarator
        break;
    }

    if (peek() == ';') consume();
    return true;
}

// =============================================================================
// parseScope  — main loop
// =============================================================================
void CHeaderParser::parseScope(CHeaderResult& result,
                               const std::string& currentNs,
                               const std::string& currentClass,
                               Linkage linkage,
                               char terminator) {
    while (!eof()) {
        skipWhitespace();
        if (eof()) break;
        if (terminator != '\0' && peek() == (char)terminator) break;
        if (peek() == '}' && terminator == '}') break;

        if (peek() == '}') {                       // stray closer: report and skip
            emitError(result, "unmatched '}' at line " + std::to_string(m_line));
            consume();
            continue;
        }

        const std::size_t before = m_pos;
        tryParseDecl(result, currentNs, currentClass, linkage);
        if (m_pos == before && !eof()) consume();  // guarantee progress
    }
}

// =============================================================================
// Public entry point
// =============================================================================
CHeaderResult CHeaderParser::parse() {
    CHeaderResult result;
    result.filePath = m_filePath;

    {   // preprocess: #if/#define handling + object-like macro expansion
        Preprocessor pp(m_defines);
        m_src = pp.run(m_src);
        result.constants = std::move(pp.constants);
        m_pos = 0; m_line = 1; m_col = 1;
    }

    parseScope(result, "", "", Linkage::Cpp, '\0');
    resolveTypeNames(result);
    return result;
}

}

}

// =============================================================================
// Optional standalone driver  —  compile with -DCHEADERPARSER_STANDALONE
// =============================================================================
#ifdef CHEADERPARSER_STANDALONE
#include <fstream>
#include <sstream>

int main(int argc, char** argv) {
    if (argc < 2) {
        std::cerr << "Usage: cheaderparser <header.h|hpp> [header2 ...]\n";
        return 1;
    }
    for (int i = 1; i < argc; ++i) {
        std::ifstream f(argv[i]);
        if (!f) { std::cerr << "Cannot open: " << argv[i] << '\n'; continue; }
        std::ostringstream ss; ss << f.rdbuf();
        Omniscript::extern_support::CHeaderParser p(ss.str(), argv[i]);
        auto r = p.parse();
        r.print(std::cout);
    }
    return 0;
}
#endif
