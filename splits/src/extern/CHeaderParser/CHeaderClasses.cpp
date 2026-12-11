#include "CHeaderParserInternal.h"

namespace Omniscript {

namespace extern_support {

// =============================================================================
// Struct / class body
// =============================================================================
void CHeaderParser::parseClassBody(CHeaderResult& result,
                                   CStructDecl& decl,
                                   const std::string& currentNs,
                                   Linkage linkage) {
    // Default access: struct/union=public, class=private (we don't enforce, just collect all)
    const std::string classNs = joinNs(currentNs, decl.name);

    std::size_t lastPos = static_cast<std::size_t>(-1);
    while (!eof() && peek() != '}') {
        skipWhitespace();
        if (eof() || peek() == '}') break;
        if (m_pos == lastPos) { consume(); continue; } // no progress: avoid an endless loop
        lastPos = m_pos;
        if (peek() == '#') { skipPreprocessor(); continue; }
        if (peek() == ';') { consume(); continue; }

        // Access specifiers
        {
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if (kw == "public" || kw == "private" || kw == "protected") {
                skipWhitespace();
                if (peek() == ':') { consume(); } // eat ':'
                continue;
            }
            m_pos = save;
        }

        // Nested struct/class/union
        {
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            // Only a real nested definition/declaration (next token '{', ':', ';' or '<').
            // 'struct Foo* p;' / 'struct Foo f;' are FIELDS and must fall through to member parsing.
            if ((kw == "struct" || kw == "class" || kw == "union") && looksLikeTagDefinition()) {
                m_pos = save; // re-parse via tryParseDecl
                tryParseDecl(result, classNs, decl.name, linkage);
                continue;
            }
            if (kw == "enum" && looksLikeTagDefinition()) {
                m_pos = save;
                tryParseDecl(result, classNs, decl.name, linkage);
                continue;
            }
            if (kw == "template") {
                m_pos = save;
                parseTemplate(result, classNs);
                continue;
            }
            if (kw == "using") {
                m_pos = save;
                parseUsing(result, classNs);
                continue;
            }
            if (kw == "typedef") {
                m_pos = save;
                parseTypedef(result, classNs);
                continue;
            }
            if (kw == "friend") {
                // Skip friend declarations
                while (!eof() && peek() != ';' && peek() != '{') consume();
                if (peek() == '{') skipBalanced('{', '}');
                if (peek() == ';') consume();
                continue;
            }
            m_pos = save;
        }

        // Try to parse a member declaration (field or method)
        bool isStatic    = false;
        bool isVirtual   = false;
        bool isInline    = false;
        bool isExplicit  = false;
        bool isConstexpr = false;
        bool isConst     = false;

        // Consume leading specifiers
        while (true) {
            skipWhitespace();
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if      (kw == "static")    { isStatic    = true; continue; }
            else if (kw == "virtual")   { isVirtual   = true; continue; }
            else if (kw == "inline" || kw == "__inline" || kw == "__inline__") { isInline = true; continue; }
            else if (kw == "explicit")  { isExplicit  = true; continue; }
            else if (kw == "constexpr") { isConstexpr = true; continue; }
            else if (kw == "const")     { isConst     = true; continue; } // leading const
            else if (kw == "__declspec" || kw == "__attribute__") {
                skipWhitespace(); if (peek()=='(') skipBalanced('(',')'); continue;
            }
            else if (kw == "operator") {
                // operator overload — capture op symbol then parse as function
                skipWhitespace();
                std::string opSym;
                while (!eof() && peek() != '(' && !std::isspace((unsigned char)peek()))
                    opSym += consume();
                skipWhitespace();
                if (peek() == '(') {
                    consume();
                    bool isVar = false;
                    CFunctionDecl fn;
                    fn.ns        = currentNs;
                    fn.classOwner= decl.name;
                    fn.name      = "operator" + opSym;
                    fn.isOperator= true;
                    fn.isStatic  = isStatic;
                    fn.isVirtual = isVirtual;
                    fn.isInline  = isInline;
                    fn.isConstexpr=isConstexpr;
                    fn.linkage   = linkage;
                    fn.params    = parseParamList(isVar);
                    fn.isVariadic= isVar;
                    if (!eof() && peek()==')') consume();
                    parseTrailingFnQualifiers(fn);
                    if (peek() == '{') skipBalanced('{', '}'); // skip body
                    else if (peek() == ';') consume();
                    result.functions.push_back(std::move(fn));
                }
                break;
            }
            m_pos = save;
            break;
        }
        (void)isExplicit;

        skipWhitespace();

        // Constructor / destructor detection:
        // If the next identifier matches the class name → ctor
        // If '~' → dtor
        if (peek() == '~') {
            consume();
            skipWhitespace();
            std::string dname = readIdentifier();
            skipWhitespace();
            if (peek() == '(') {
                consume();
                bool isVar = false;
                CFunctionDecl fn;
                fn.ns          = currentNs;
                fn.classOwner  = decl.name;
                fn.name        = "~" + dname;
                fn.isDestructor= true;
                fn.isVirtual   = isVirtual;
                fn.isInline    = isInline;
                fn.linkage     = linkage;
                fn.params      = parseParamList(isVar);
                if (!eof() && peek()==')') consume();
                parseTrailingFnQualifiers(fn);
                if (peek() == '{') skipBalanced('{', '}');
                else if (peek() == ';') consume();
                result.functions.push_back(std::move(fn));
            }
            continue;
        }

        CType baseType;
        // Check for ctor: identifier == class name followed by '('
        {
            std::size_t save = m_pos;
            std::string id = readIdentifier();
            skipWhitespace();
            if (id == decl.name && peek() == '(') {
                consume();
                bool isVar = false;
                CFunctionDecl fn;
                fn.ns           = currentNs;
                fn.classOwner   = decl.name;
                fn.name         = id;
                fn.isConstructor= true;
                fn.isExplicit   = false; // already consumed 'explicit' above
                fn.isInline     = isInline;
                fn.isConstexpr  = isConstexpr;
                fn.linkage      = linkage;
                fn.params       = parseParamList(isVar);
                fn.isVariadic   = isVar;
                if (!eof() && peek()==')') consume();
                parseTrailingFnQualifiers(fn);
                if (peek() == '{') skipBalanced('{', '}');
                else if (peek() == ';') consume();
                result.functions.push_back(std::move(fn));
                continue;
            }
            m_pos = save;
        }

        baseType = parseType();
        if (isConst && !baseType.qualifiers.empty()) { /* already in qualifiers */ }
        if (isConst) baseType.qualifiers.push_back("const");

        if (baseType.base.empty()) {
            // Nothing parseable — skip line
            while (!eof() && peek() != ';' && peek() != '}') consume();
            if (peek() == ';') consume();
            continue;
        }

        skipWhitespace();

        // operator overload with return type already parsed
        if (matchKw("operator")) {
            skipWhitespace();
            std::string opSym;
            while (!eof() && peek() != '(' && !std::isspace((unsigned char)peek()))
                opSym += consume();
            skipWhitespace();
            if (peek() == '(') {
                consume();
                bool isVar = false;
                CFunctionDecl fn;
                fn.ns         = currentNs;
                fn.classOwner = decl.name;
                fn.name       = "operator" + opSym;
                fn.returnType = baseType;
                fn.isOperator = true;
                fn.isStatic   = isStatic;
                fn.isVirtual  = isVirtual;
                fn.isInline   = isInline;
                fn.isConstexpr= isConstexpr;
                fn.linkage    = linkage;
                fn.params     = parseParamList(isVar);
                fn.isVariadic = isVar;
                if (!eof() && peek()==')') consume();
                parseTrailingFnQualifiers(fn);
                if (peek() == '{') skipBalanced('{', '}');
                else if (peek() == ';') consume();
                result.functions.push_back(std::move(fn));
            }
            continue;
        }

        // Declarator
        CType declType = baseType;
        std::string name;
        parseDeclarator(declType, name);
        skipWhitespace();

        // Function-pointer field: ret (*name)(params);  -> opaque pointer field
        if (name.empty() && peek() == '(') {
            std::size_t fpSave = m_pos;
            consume(); skipWhitespace();
            if (isIdentStart(peek())) {            // calling-convention macro: (CALLBACK *cb)
                std::size_t s3 = m_pos; readIdentifier(); skipWhitespace();
                if (peek() != '*') m_pos = s3;
            }
            if (peek() == '*') {
                consume(); skipWhitespace();
                name = readIdentifier(); skipWhitespace();
                if (peek() == ')') consume();
                skipWhitespace();
                if (peek() == '(') { consume(); bool iv = false; parseParamList(iv); skipWhitespace(); if (peek() == ')') consume(); }
                declType = CType();
                declType.base = "void";
                declType.pointers = 1;
            } else {
                m_pos = fpSave;
            }
        }

        if (!eof() && peek() == '(') {
            // Method
            consume();
            bool isVar = false;
            CFunctionDecl fn;
            fn.ns         = currentNs;
            fn.classOwner = decl.name;
            fn.name       = name;
            fn.returnType = declType;
            fn.isStatic   = isStatic;
            fn.isVirtual  = isVirtual;
            fn.isInline   = isInline;
            fn.isConstexpr= isConstexpr;
            fn.linkage    = linkage;
            fn.params     = parseParamList(isVar);
            fn.isVariadic = isVar;
            if (!eof() && peek()==')') consume();
            parseTrailingFnQualifiers(fn);
            // Skip body if inline definition
            skipWhitespace();
            if (peek() == '{') skipBalanced('{', '}');
            else if (peek() == ';') consume();
            result.functions.push_back(std::move(fn));
        } else {
            // Field(s): one or more declarators separated by ','   (float x, y;)
            CType       ftype = declType;
            std::string fname = name;
            while (true) {
                CField field;
                field.type     = ftype;
                field.name     = fname;
                field.isStatic = isStatic;
                field.isConst  = isConstexpr ||
                                 std::find(ftype.qualifiers.begin(), ftype.qualifiers.end(), "const")
                                     != ftype.qualifiers.end();
                skipWhitespace();
                // Bit field
                if (peek() == ':') {
                    consume(); skipWhitespace();
                    field.isBitField = true;
                    std::string bw = captureExpr(";,}");
                    try { field.bitWidth = std::stoi(bw); } catch (...) {}
                }
                // Default member initializer
                if (peek() == '=') {
                    consume(); skipWhitespace();
                    field.defaultValue = captureExpr(";,}");
                }
                if (!field.name.empty()) decl.fields.push_back(std::move(field));
                skipWhitespace();
                if (peek() == ',') {
                    consume(); skipWhitespace();
                    ftype = baseType;
                    fname.clear();
                    parseDeclarator(ftype, fname);
                    continue;
                }
                break;
            }
            if (peek() == ';') consume();
        }
    }
}

// =============================================================================
// parseClassOrStruct
// =============================================================================
void CHeaderParser::parseClassOrStruct(CHeaderResult& result,
                                       const std::string& currentNs,
                                       const std::string& keyword) {
    CStructDecl decl;
    decl.ns   = currentNs;
    decl.kind = keyword;
    const bool inTypedef = m_inTypedef;   // consumed here; nested tags are unaffected
    m_inTypedef = false;
    skipWhitespace();
    skipAttributes();

    // Optional name
    if (!eof() && isIdentStart(peek()))
        decl.name = readIdentifier();

    skipWhitespace();

    // Base list: struct Foo : public Bar, Baz { ... }
    if (peek() == ':') {
        consume();
        while (!eof() && peek() != '{' && peek() != ';') {
            skipWhitespace();
            // skip access specifier
            std::size_t save = m_pos;
            std::string kw = readIdentifier();
            if (kw == "public" || kw == "private" || kw == "protected" || kw == "virtual") {
                skipWhitespace(); continue;
            }
            m_pos = save;
            std::string base = readScopedName();
            if (!base.empty()) decl.bases.push_back(base);
            skipWhitespace();
            if (peek() == ',') consume();
        }
        skipWhitespace();
    }

    if (peek() == ';') {
        // Forward declaration
        consume();
        result.structs.push_back(decl);
        return;
    }

    if (peek() != '{') {
        // 'typedef struct Foo Foo;' / 'typedef struct Foo *FooPtr;'
        bool known = false;
        for (const auto& s : result.structs) if (s.name == decl.name) { known = true; break; }
        if (!known) result.structs.push_back(decl);
        if (inTypedef) parseTypedefDeclarators(result, currentNs, decl.name);
        return;
    }
    consume(); // '{'
    decl.isDefinition = true;
    parseClassBody(result, decl, currentNs, m_linkage);
    if (!eof() && peek() == '}') consume();

    skipWhitespace();

    // typedef struct [Tag] { ... } Alias, *AliasPtr;
    if (inTypedef) {
        if (decl.name.empty()) {            // anonymous: named after the first alias
            const std::size_t save = m_pos;
            CType probe; std::string first;
            parseDeclarator(probe, first);
            m_pos = save;
            decl.name = first;
        }
        const std::string tagName = decl.name;
        result.structs.push_back(std::move(decl));
        parseTypedefDeclarators(result, currentNs, tagName);
        return;
    }

    // Optional declarator after the body: struct Foo { ... } varName;
    if (!eof() && peek() != ';') {
        CType t; t.base = keyword + ' ' + decl.name;
        std::string varName;
        parseDeclarator(t, varName);
        if (!varName.empty()) {
            CVarDecl v; v.ns = currentNs; v.type = t; v.name = varName;
            result.variables.push_back(v);
        }
    }
    if (peek() == ';') consume();

    result.structs.push_back(std::move(decl));
}

// =============================================================================
// parseEnum
// =============================================================================
void CHeaderParser::parseEnum(CHeaderResult& result, const std::string& currentNs) {
    CEnumDecl decl;
    decl.ns = currentNs;
    const bool inTypedef = m_inTypedef;
    m_inTypedef = false;
    skipWhitespace();

    // enum class / enum struct
    {
        std::size_t save = m_pos;
        std::string kw = readIdentifier();
        if (kw == "class" || kw == "struct") { decl.isClass = true; skipWhitespace(); }
        else m_pos = save;
    }

    if (!eof() && isIdentStart(peek())) {
        decl.name = readIdentifier();
        skipWhitespace();
    }

    // underlying type: enum class E : uint32_t
    if (peek() == ':') {
        consume();
        skipWhitespace();
        { CType ut = parseType(); decl.underlying = ut.toString(); }  // e.g. 'unsigned char'
        skipWhitespace();
    }

    if (peek() == ';') { consume(); result.enums.push_back(decl); return; }
    if (peek() != '{') {
        result.enums.push_back(decl);
        if (inTypedef) parseTypedefDeclarators(result, currentNs, decl.name);
        return;
    }
    consume(); // '{'

    while (!eof() && peek() != '}') {
        skipWhitespace();
        if (peek() == '}') break;
        if (peek() == '#') { skipPreprocessor(); continue; }
        if (peek() == ';') { consume(); continue; }

        std::string ename = readIdentifier();
        if (ename.empty()) { consume(); continue; }

        skipWhitespace();
        std::string value;
        if (peek() == '=') {
            consume(); skipWhitespace();
            value = captureExpr(",}");
        }
        decl.enumerators.emplace_back(std::move(ename), std::move(value));

        skipWhitespace();
        if (peek() == ',') consume();
    }

    if (peek() == '}') consume();
    skipWhitespace();

    // typedef enum [Tag] { ... } Alias;
    if (inTypedef) {
        if (decl.name.empty()) {
            const std::size_t save = m_pos;
            CType probe; std::string first;
            parseDeclarator(probe, first);
            m_pos = save;
            decl.name = first;
        }
        const std::string tagName = decl.name;
        result.enums.push_back(std::move(decl));
        parseTypedefDeclarators(result, currentNs, tagName);
        return;
    }

    if (peek() == ';') consume();
    result.enums.push_back(std::move(decl));
}

}

}
