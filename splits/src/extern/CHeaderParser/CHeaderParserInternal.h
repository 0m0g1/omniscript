// CHeaderParserInternal.h
// Shared includes and file-local helpers for the CHeaderParser.cpp split.
// Private to these files: include it only from the .cpp files next to it.
#pragma once
// engine/src/omniscript/extern/CHeaderParser.cpp
//
// C and C++ header parser for OmniScript's `extern` FFI system.
//
// Handles:
//   C:
//     Function prototypes, variable declarations, struct/union definitions,
//     enums, typedefs (including function-pointer typedefs), extern "C" blocks,
//     preprocessor lines (skipped), line/block comments.
//
//   C++:
//     Namespaces (nested, anonymous), classes/structs with base lists,
//     public/protected/private access specifiers, member functions,
//     constructors/destructors, virtual/override/pure-virtual, static members,
//     const/noexcept trailing qualifiers, operator overloads, templates
//     (declaration captured, body skipped), enum class / enum struct,
//     'using' type aliases, inline variables, constexpr, default arguments,
//     rvalue references (&&), deleted/defaulted functions (skipped).

#include <omniscript/extern/CHeaderParser.h>

#include <algorithm>
#include <cassert>
#include <cctype>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <set>
#include <sstream>
#include <unordered_map>

namespace Omniscript {
namespace extern_support {

// =============================================================================
// Minimal C preprocessor
//
//   - #define NAME value      (object-like macros are expanded in the text)
//   - #define NAME(args) ...  (function-like: recorded, NOT expanded)
//   - #undef, #if / #ifdef / #ifndef / #elif / #else / #endif (with defined(),
//     integer arithmetic, comparisons, && || ! ?:), inactive regions removed
//   - all other directives (#include, #pragma, #error, ...) are dropped
//   - numeric / string object-like macros are also reported as constants
//
// Directive lines are replaced by blank lines so line numbers stay stable.
// =============================================================================
namespace {

struct PPMacro { std::string value; bool funcLike = false; };

static bool ppIdentStart(char c) { return std::isalpha((unsigned char)c) || c == '_'; }
static bool ppIdentCont (char c) { return std::isalnum((unsigned char)c) || c == '_'; }

static std::string ppTrim(const std::string& s) {
    std::size_t b = 0, e = s.size();
    while (b < e && std::isspace((unsigned char)s[b])) ++b;
    while (e > b && std::isspace((unsigned char)s[e - 1])) --e;
    return s.substr(b, e - b);
}

class Preprocessor {
public:
    std::unordered_map<std::string, PPMacro> macros;
    std::vector<CVarDecl>                    constants;

    explicit Preprocessor(const std::vector<std::pair<std::string, std::string>>& defs) {
        for (const auto& d : defs) macros[d.first] = PPMacro{ d.second, false };
    }

    std::string run(const std::string& src) {
        std::string out;
        out.reserve(src.size());
        const std::size_t n = src.size();
        std::size_t i = 0;
        bool lineStart = true;

        while (i < n) {
            const char c = src[i];

            if (lineStart) {
                std::size_t j = i;
                while (j < n && (src[j] == ' ' || src[j] == '\t')) ++j;
                if (j < n && src[j] == '#') {
                    i = j + 1;
                    std::string line;
                    int extraLines = 0;
                    while (i < n) {
                        if (src[i] == '\\' && i + 1 < n && src[i + 1] == '\n') { i += 2; ++extraLines; line += ' '; continue; }
                        if (src[i] == '\\' && i + 2 < n && src[i + 1] == '\r' && src[i + 2] == '\n') { i += 3; ++extraLines; line += ' '; continue; }
                        if (src[i] == '\n') break;
                        if (src[i] == '/' && i + 1 < n && src[i + 1] == '/') { while (i < n && src[i] != '\n') ++i; break; }
                        if (src[i] == '/' && i + 1 < n && src[i + 1] == '*') {
                            i += 2;
                            while (i + 1 < n && !(src[i] == '*' && src[i + 1] == '/')) { if (src[i] == '\n') ++extraLines; ++i; }
                            i = std::min(n, i + 2);
                            line += ' ';
                            continue;
                        }
                        if (src[i] == '"') {
                            line += src[i++];
                            while (i < n && src[i] != '"' && src[i] != '\n') {
                                if (src[i] == '\\' && i + 1 < n) line += src[i++];
                                line += src[i++];
                            }
                            if (i < n && src[i] == '"') line += src[i++];
                            continue;
                        }
                        line += src[i++];
                    }
                    directive(line);
                    out.append((std::size_t)extraLines, '\n');
                    lineStart = false;      // the '\n' is copied by the generic path below
                    continue;
                }
            }

            if (c == '\n') { out += '\n'; ++i; lineStart = true; continue; }
            if (c == '\r') { out += c; ++i; continue; }

            // line comment
            if (c == '/' && i + 1 < n && src[i + 1] == '/') {
                while (i < n && src[i] != '\n') { if (active()) out += src[i]; ++i; }
                continue;
            }
            // block comment
            if (c == '/' && i + 1 < n && src[i + 1] == '*') {
                if (active()) out += "/*";
                i += 2;
                while (i + 1 < n && !(src[i] == '*' && src[i + 1] == '/')) {
                    if (src[i] == '\n' || active()) out += src[i];
                    ++i;
                }
                if (i + 1 < n) { if (active()) out += "*/"; i += 2; } else i = n;
                lineStart = false;
                continue;
            }
            // string / char literal
            if (c == '"' || c == '\'') {
                const char q = c;
                if (active()) out += c;
                ++i;
                while (i < n && src[i] != q && src[i] != '\n') {
                    if (src[i] == '\\' && i + 1 < n) { if (active()) out += src[i]; ++i; }
                    if (active()) out += src[i];
                    ++i;
                }
                if (i < n && src[i] == q) { if (active()) out += q; ++i; }
                lineStart = false;
                continue;
            }
            // pp-number (never macro-expanded)
            if (std::isdigit((unsigned char)c) || (c == '.' && i + 1 < n && std::isdigit((unsigned char)src[i + 1]))) {
                std::size_t s0 = i;
                while (i < n && (ppIdentCont(src[i]) || src[i] == '.' ||
                       ((src[i] == '+' || src[i] == '-') && i > s0 && (src[i - 1] == 'e' || src[i - 1] == 'E' || src[i - 1] == 'p' || src[i - 1] == 'P')
                        && !(src[s0] == '0' && s0 + 1 < n && (src[s0 + 1] == 'x' || src[s0 + 1] == 'X') && (src[i - 1] == 'e' || src[i - 1] == 'E')))))
                    ++i;
                if (active()) out.append(src, s0, i - s0);
                lineStart = false;
                continue;
            }
            // identifier -> macro expansion
            if (ppIdentStart(c)) {
                std::size_t s0 = i;
                while (i < n && ppIdentCont(src[i])) ++i;
                if (active()) {
                    std::set<std::string> disabled;
                    out += expandIdent(src.substr(s0, i - s0), disabled, 0);
                }
                lineStart = false;
                continue;
            }

            if (active()) out += c;
            ++i;
            if (c != ' ' && c != '\t') lineStart = false;
        }
        return out;
    }

private:
    struct Cond { bool parentActive; bool active; bool taken; };
    std::vector<Cond> stack_;

    bool active() const { return stack_.empty() || stack_.back().active; }

    // ---- macro expansion ----------------------------------------------------
    std::string expandIdent(const std::string& id, std::set<std::string>& disabled, int depth) const {
        auto it = macros.find(id);
        if (it == macros.end() || it->second.funcLike || disabled.count(id) || depth > 16) return id;
        disabled.insert(id);
        std::string r = expandText(it->second.value, disabled, depth + 1);
        disabled.erase(id);
        return r;
    }

    std::string expandText(const std::string& text, std::set<std::string>& disabled, int depth) const {
        std::string out;
        std::size_t i = 0, n = text.size();
        while (i < n) {
            const char c = text[i];
            if (c == '"' || c == '\'') {
                const char q = c; out += c; ++i;
                while (i < n && text[i] != q) { if (text[i] == '\\' && i + 1 < n) out += text[i++]; out += text[i++]; }
                if (i < n) out += text[i++];
                continue;
            }
            if (std::isdigit((unsigned char)c)) {
                while (i < n && (ppIdentCont(text[i]) || text[i] == '.')) out += text[i++];
                continue;
            }
            if (ppIdentStart(c)) {
                std::size_t s0 = i;
                while (i < n && ppIdentCont(text[i])) ++i;
                out += expandIdent(text.substr(s0, i - s0), disabled, depth);
                continue;
            }
            out += c; ++i;
        }
        return out;
    }

    std::string expandFull(const std::string& text) const {
        std::set<std::string> disabled;
        return expandText(text, disabled, 0);
    }

    // ---- directives ---------------------------------------------------------
    void directive(const std::string& rawLine) {
        std::string line = ppTrim(rawLine);
        std::size_t k = 0;
        while (k < line.size() && ppIdentCont(line[k])) ++k;
        const std::string dir  = line.substr(0, k);
        const std::string rest = ppTrim(line.substr(k));

        if (dir == "if")      { bool pa = active(); bool c = pa && eval(rest);              stack_.push_back({pa, c, c}); return; }
        if (dir == "ifdef")   { bool pa = active(); bool c = pa && macros.count(firstIdent(rest)); stack_.push_back({pa, c, c}); return; }
        if (dir == "ifndef")  { bool pa = active(); bool c = pa && !macros.count(firstIdent(rest)); stack_.push_back({pa, c, c}); return; }
        if (dir == "elif") {
            if (stack_.empty()) return;
            Cond& t = stack_.back();
            if (!t.parentActive || t.taken) t.active = false;
            else { bool c = eval(rest); t.active = c; t.taken = c; }
            return;
        }
        if (dir == "else") {
            if (stack_.empty()) return;
            Cond& t = stack_.back();
            t.active = t.parentActive && !t.taken;
            t.taken = true;
            return;
        }
        if (dir == "endif") { if (!stack_.empty()) stack_.pop_back(); return; }

        if (!active()) return;

        if (dir == "define") {
            std::size_t p = 0;
            while (p < rest.size() && ppIdentCont(rest[p])) ++p;
            const std::string name = rest.substr(0, p);
            if (name.empty()) return;
            PPMacro m;
            if (p < rest.size() && rest[p] == '(') {
                m.funcLike = true;
                std::size_t close = rest.find(')', p);
                m.value = close == std::string::npos ? "" : ppTrim(rest.substr(close + 1));
            } else {
                m.value = ppTrim(rest.substr(p));
            }
            macros[name] = m;
            if (!m.funcLike) recordConstant(name, m.value);
            return;
        }
        if (dir == "undef") { macros.erase(firstIdent(rest)); return; }
        // include / pragma / error / warning / line: ignored
    }

    static std::string firstIdent(const std::string& s) {
        std::size_t i = 0;
        while (i < s.size() && !ppIdentStart(s[i])) ++i;
        std::size_t b = i;
        while (i < s.size() && ppIdentCont(s[i])) ++i;
        return s.substr(b, i - b);
    }

    // ---- constants ----------------------------------------------------------
    static std::string stripNumSuffixes(const std::string& v, bool& isLong, bool& isFloat) {
        std::string out;
        std::size_t i = 0, n = v.size();
        while (i < n) {
            if (std::isdigit((unsigned char)v[i]) || (v[i] == '.' && i + 1 < n && std::isdigit((unsigned char)v[i + 1]))) {
                std::size_t s0 = i;
                while (i < n && (std::isalnum((unsigned char)v[i]) || v[i] == '.' ||
                       ((v[i] == '+' || v[i] == '-') && i > s0 && (v[i - 1] == 'e' || v[i - 1] == 'E')
                        && !(v[s0] == '0' && s0 + 1 < n && (v[s0 + 1] == 'x' || v[s0 + 1] == 'X')))))
                    ++i;
                std::string tok = v.substr(s0, i - s0);
                const bool hex = tok.size() > 1 && tok[0] == '0' && (tok[1] == 'x' || tok[1] == 'X');
                if (!hex && (tok.find('.') != std::string::npos || tok.find('e') != std::string::npos || tok.find('E') != std::string::npos))
                    isFloat = true;
                while (!tok.empty() && (tok.back() == 'u' || tok.back() == 'U' || tok.back() == 'l' || tok.back() == 'L' ||
                                        (!hex && isFloat && (tok.back() == 'f' || tok.back() == 'F')))) {
                    if (tok.back() == 'l' || tok.back() == 'L') isLong = true;
                    tok.pop_back();
                }
                if (hex && tok.size() > 10) isLong = true;
                out += tok;
            } else {
                out += v[i++];
            }
        }
        return out;
    }

    void recordConstant(const std::string& name, const std::string& rawValue) {
        std::string v = ppTrim(expandFull(rawValue));
        if (v.empty()) return;

        CVarDecl c;
        c.name = name;
        c.isConst = true;

        // string literal
        if (v.size() >= 2 && v.front() == '"' && v.back() == '"' && v.find('"', 1) == v.size() - 1) {
            c.type.base = "char";
            c.type.pointers = 1;
            c.defaultValue = v;
        } else {
            // numeric expression: only digits, operators, parens
            bool sawDigit = false;
            for (std::size_t i = 0; i < v.size();) {
                char ch = v[i];
                if (std::isdigit((unsigned char)ch) || (ch == '.' && i + 1 < v.size() && std::isdigit((unsigned char)v[i + 1]))) {
                    sawDigit = true;
                    std::size_t s0 = i;
                    while (i < v.size() && (std::isalnum((unsigned char)v[i]) || v[i] == '.' ||
                           ((v[i] == '+' || v[i] == '-') && i > s0 && (v[i - 1] == 'e' || v[i - 1] == 'E')
                            && !(v[s0] == '0' && s0 + 1 < v.size() && (v[s0 + 1] == 'x' || v[s0 + 1] == 'X')))))
                        ++i;
                    continue;
                }
                if (std::isspace((unsigned char)ch) || std::strchr("+-*/%()<>|&^~", ch)) { ++i; continue; }
                return; // identifiers, casts, etc. -> not a plain constant
            }
            if (!sawDigit) return;
            bool isLong = false, isFloat = false;
            c.defaultValue = stripNumSuffixes(v, isLong, isFloat);
            c.type.base = isFloat ? "double" : (isLong ? "long long" : "int");
        }

        for (auto& e : constants) if (e.name == name) { e = c; return; }
        constants.push_back(std::move(c));
    }

    // ---- #if expression evaluation -------------------------------------------
    bool eval(const std::string& expr) const {
        // 1. defined X / defined(X) and __has_* (-> 0)
        std::string t;
        for (std::size_t i = 0; i < expr.size();) {
            if (ppIdentStart(expr[i])) {
                std::size_t s0 = i;
                while (i < expr.size() && ppIdentCont(expr[i])) ++i;
                std::string id = expr.substr(s0, i - s0);
                if (id == "defined") {
                    while (i < expr.size() && std::isspace((unsigned char)expr[i])) ++i;
                    bool paren = i < expr.size() && expr[i] == '(';
                    if (paren) ++i;
                    while (i < expr.size() && std::isspace((unsigned char)expr[i])) ++i;
                    std::size_t b = i;
                    while (i < expr.size() && ppIdentCont(expr[i])) ++i;
                    std::string nm = expr.substr(b, i - b);
                    if (paren) { while (i < expr.size() && expr[i] != ')') ++i; if (i < expr.size()) ++i; }
                    t += macros.count(nm) ? " 1 " : " 0 ";
                } else if (id.rfind("__has_", 0) == 0) {
                    while (i < expr.size() && std::isspace((unsigned char)expr[i])) ++i;
                    if (i < expr.size() && expr[i] == '(') {
                        int d = 0;
                        while (i < expr.size()) { if (expr[i] == '(') ++d; else if (expr[i] == ')') { if (--d == 0) { ++i; break; } } ++i; }
                    }
                    t += " 0 ";
                } else t += id;
            } else t += expr[i++];
        }
        // 2. macro expansion
        t = expandFull(t);
        // 3. evaluate
        Eval ev{t, 0};
        long long v = ev.ternary();
        return v != 0;
    }

    struct Eval {
        const std::string& s;
        std::size_t p;

        void ws() { while (p < s.size() && std::isspace((unsigned char)s[p])) ++p; }
        bool eat(const char* op) {
            ws();
            std::size_t l = std::strlen(op);
            if (s.compare(p, l, op) == 0) { p += l; return true; }
            return false;
        }
        bool peekIs(const char* op) { ws(); return s.compare(p, std::strlen(op), op) == 0; }

        long long ternary() {
            long long c = lor();
            ws();
            if (p < s.size() && s[p] == '?') {
                ++p; long long a = ternary(); ws();
                if (p < s.size() && s[p] == ':') ++p;
                long long b = ternary();
                return c ? a : b;
            }
            return c;
        }
        long long lor()  { long long v = land(); while (eat("||")) { long long r = land(); v = (v || r); } return v; }
        long long land() { long long v = bor();  while (eat("&&")) { long long r = bor();  v = (v && r); } return v; }
        long long bor()  { long long v = bxor(); while (peekIs("|") && !peekIs("||")) { ++p; v |= bxor(); } return v; }
        long long bxor() { long long v = band(); while (eat("^")) v ^= band(); return v; }
        long long band() { long long v = eq();   while (peekIs("&") && !peekIs("&&")) { ++p; v &= eq(); } return v; }
        long long eq() {
            long long v = rel();
            for (;;) {
                if (eat("==")) v = (v == rel());
                else if (eat("!=")) v = (v != rel());
                else break;
            }
            return v;
        }
        long long rel() {
            long long v = shift();
            for (;;) {
                if (eat("<=")) v = (v <= shift());
                else if (eat(">=")) v = (v >= shift());
                else if (peekIs("<") && !peekIs("<<")) { ++p; v = (v < shift()); }
                else if (peekIs(">") && !peekIs(">>")) { ++p; v = (v > shift()); }
                else break;
            }
            return v;
        }
        long long shift() {
            long long v = add();
            for (;;) {
                if (eat("<<")) v = v << (add() & 63);
                else if (eat(">>")) v = v >> (add() & 63);
                else break;
            }
            return v;
        }
        long long add() {
            long long v = mul();
            for (;;) {
                if (eat("+")) v += mul();
                else if (eat("-")) v -= mul();
                else break;
            }
            return v;
        }
        long long mul() {
            long long v = unary();
            for (;;) {
                if (eat("*")) v *= unary();
                else if (eat("/")) { long long r = unary(); v = r ? v / r : 0; }
                else if (eat("%")) { long long r = unary(); v = r ? v % r : 0; }
                else break;
            }
            return v;
        }
        long long unary() {
            ws();
            if (eat("!")) return !unary();
            if (eat("~")) return ~unary();
            if (eat("-")) return -unary();
            if (eat("+")) return unary();
            return primary();
        }
        long long primary() {
            ws();
            if (p >= s.size()) return 0;
            if (s[p] == '(') { ++p; long long v = ternary(); ws(); if (p < s.size() && s[p] == ')') ++p; return v; }
            if (s[p] == '\'') {
                ++p; long long v = 0;
                if (p < s.size()) { v = (unsigned char)s[p]; if (s[p] == '\\' && p + 1 < s.size()) { ++p; v = (unsigned char)s[p]; } ++p; }
                if (p < s.size() && s[p] == '\'') ++p;
                return v;
            }
            if (std::isdigit((unsigned char)s[p])) {
                std::size_t b = p;
                while (p < s.size() && std::isalnum((unsigned char)s[p])) ++p;
                std::string tok = s.substr(b, p - b);
                while (!tok.empty() && (tok.back() == 'u' || tok.back() == 'U' || tok.back() == 'l' || tok.back() == 'L')) tok.pop_back();
                return (long long)std::strtoull(tok.c_str(), nullptr, 0);
            }
            if (ppIdentStart(s[p])) { while (p < s.size() && ppIdentCont(s[p])) ++p; return 0; } // unknown identifier -> 0
            ++p; // unexpected char
            return 0;
        }
    };
};

// =============================================================================
// Post-parse name resolution
//   - typedef'd names   -> their underlying type (function pointers -> void*)
//   - enum names        -> int / underlying type
//   - opaque structs    -> void   (so  Foo*  becomes  void*)
//   - typedef struct _Foo {..} Foo;  -> the struct is renamed Foo
// =============================================================================
static std::string stripTagPrefix(const std::string& b) {
    for (const char* prefix : { "enum class ", "enum struct ", "struct ", "union ", "class ", "enum " }) {
        const std::size_t pl = std::strlen(prefix);
        if (b.size() > pl && b.compare(0, pl, prefix) == 0) return b.substr(pl);
    }
    return b;
}

static void resolveTypeNames(CHeaderResult& r) {
    std::unordered_map<std::string, CType> alias;

    // enums -> integer types
    for (const auto& e : r.enums) {
        if (e.name.empty()) continue;
        CType t; t.base = e.underlying.empty() ? "int" : e.underlying;
        alias[e.name] = t;
    }

    // opaque structs (declared, never defined) -> void
    std::set<std::string> defined;
    for (const auto& s : r.structs) if (s.isDefinition) defined.insert(s.name);
    for (const auto& s : r.structs)
        if (!s.isDefinition && !s.name.empty() && !defined.count(s.name)) {
            CType t; t.base = "void";
            alias[s.name] = t;
        }

    // typedefs
    std::set<std::string> renamed;
    for (const auto& td : r.typedefs) {
        CType t = td.underlyingType;
        if (t.base.find("(*)") != std::string::npos) {      // function pointer
            t.base = "void"; t.pointers = 1; t.qualifiers.clear(); t.isArray = false; t.isConstPtr = false;
        }
        const std::string target = stripTagPrefix(t.base);
        if (td.alias == target && t.pointers == 0) continue; // typedef struct Foo Foo;

        // typedef struct _Foo {..} Foo;  ->  rename the struct to Foo
        if (t.pointers == 0 && !target.empty() && target[0] == '_' && !renamed.count(target)) {
            bool done = false;
            for (auto& s : r.structs) {
                if (s.name == target && s.isDefinition) { s.name = td.alias; done = true; break; }
            }
            if (done) {
                renamed.insert(target);
                CType nt; nt.base = td.alias;
                alias[target] = nt;
                continue;
            }
        }
        alias[td.alias] = t;
    }

    auto fix = [&](CType& ty) {
        for (int guard = 0; guard < 8; ++guard) {
            const std::string b = stripTagPrefix(ty.base);
            auto it = alias.find(b);
            if (it == alias.end()) { ty.base = b; break; }
            const CType& a = it->second;
            CType n = a;
            n.pointers += ty.pointers;
            n.isRef      = ty.isRef;
            n.isRvalRef  = ty.isRvalRef;
            n.isConstPtr = ty.isConstPtr;
            if (ty.isArray) { n.isArray = true; n.arraySize = ty.arraySize; }
            n.qualifiers.insert(n.qualifiers.begin(), ty.qualifiers.begin(), ty.qualifiers.end());
            const bool same = stripTagPrefix(n.base) == b && n.pointers == ty.pointers;
            ty = n;
            if (same) break;
        }
    };

    for (auto& f : r.functions) { fix(f.returnType); for (auto& p : f.params) fix(p.type); }
    for (auto& v : r.variables) fix(v.type);
    for (auto& s : r.structs)   for (auto& f : s.fields) fix(f.type);
}

} // anonymous namespace

// =============================================================================
// Print helpers
// =============================================================================
static std::string ind(int n) { return std::string(static_cast<std::size_t>(n * 2), ' '); }

} // namespace extern_support
} // namespace Omniscript
