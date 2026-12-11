// src/Formatter.cpp
#include <omniscript/Tooling/Formatter.h>
#include <omniscript/Frontend/Parser.h>

#include <algorithm>
#include <cctype>
#include <deque>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <set>
#include <sstream>
#include <unordered_map>
#include <unordered_set>

namespace Omniscript {

namespace fs = std::filesystem;

namespace {

enum class K { Word, Number, Str, Comment, Op };
enum class R { None, Binary, Unary, Ptr, Postfix, Orig, GenOpen, GenClose, TypeColon };

struct Tok {
    K kind = K::Op;
    R role = R::None;
    std::string text;
    size_t start = 0, end = 0;
    int line = 0, endLine = 0;
    std::string gap;          // original whitespace before the token (same line only)
    bool firstOnLine = false;
};

bool isIdStart(unsigned char c) { return std::isalpha(c) || c == '_' || c >= 128; }
bool isIdCont(unsigned char c) { return std::isalnum(c) || c == '_' || c >= 128; }

size_t scanInterp(const std::string& s, size_t i);

// i at the opening backtick; returns the index after the closing one.
size_t scanTemplate(const std::string& s, size_t i) {
    const size_t n = s.size();
    ++i;
    while (i < n) {
        const char c = s[i];
        if (c == '\\') { i += 2; continue; }
        if (c == '`') return i + 1;
        if (c == '$' && i + 1 < n && s[i + 1] == '{') { i = scanInterp(s, i + 2); continue; }
        ++i;
    }
    return n;
}

// i just after "${"; returns the index after the matching '}'.
size_t scanInterp(const std::string& s, size_t i) {
    const size_t n = s.size();
    int depth = 1;
    while (i < n) {
        const char c = s[i];
        if (c == '`') { i = scanTemplate(s, i); continue; }
        if (c == '"' || c == '\'') {
            ++i;
            while (i < n && s[i] != c && s[i] != '\n') { if (s[i] == '\\') ++i; ++i; }
            if (i < n && s[i] == c) ++i;
            continue;
        }
        if (c == '{') ++depth;
        else if (c == '}' && --depth == 0) return i + 1;
        ++i;
    }
    return n;
}

const char* const kOps3[] = {"<=>", "<<=", ">>=", "**=", "...", "-->"};
const char* const kOps2[] = {"::", "++", "--", "**", "+=", "-=", "*=", "/=", "%=", "==", "!=", "<=", ">=", "&&",
                             "||", "^^", "&=", "|=", "^=", "<<", ">>", "=>", "->", "??", "?.", "|>", ".."};

std::vector<Tok> scan(const std::string& s) {
    std::vector<Tok> out;
    const size_t n = s.size();
    size_t i = 0;
    int line = 1;
    while (i < n) {
        const unsigned char c = static_cast<unsigned char>(s[i]);
        if (c == '\n') { ++line; ++i; continue; }
        if (c == ' ' || c == '\t' || c == '\r' || c == '\f' || c == '\v') { ++i; continue; }

        Tok t;
        t.start = i;
        t.line = line;
        size_t e = i;

        if (c == '/' && i + 1 < n && s[i + 1] == '/') {
            while (e < n && s[e] != '\n') ++e;
            size_t te = e;
            while (te > i && (s[te - 1] == '\r' || s[te - 1] == ' ' || s[te - 1] == '\t')) --te;
            t.kind = K::Comment;
            t.text = s.substr(i, te - i);
        } else if (c == '/' && i + 1 < n && s[i + 1] == '*') {
            int d = 1;
            e = i + 2;
            while (e < n && d > 0) {
                if (s[e] == '/' && e + 1 < n && s[e + 1] == '*') { ++d; e += 2; }
                else if (s[e] == '*' && e + 1 < n && s[e + 1] == '/') { --d; e += 2; }
                else ++e;
            }
            t.kind = K::Comment;
            t.text = s.substr(i, e - i);
        } else if (c == '"' || c == '\'') {
            e = i + 1;
            while (e < n && s[e] != static_cast<char>(c) && s[e] != '\n') { if (s[e] == '\\' && e + 1 < n) ++e; ++e; }
            if (e < n && s[e] == static_cast<char>(c)) ++e;
            t.kind = K::Str;
            t.text = s.substr(i, e - i);
            while (!t.text.empty() && t.text.back() == '\r') t.text.pop_back();
        } else if (c == '`') {
            e = scanTemplate(s, i);
            t.kind = K::Str;
            t.text = s.substr(i, e - i);
        } else if ((c == 'r' || c == 'R') && i + 1 < n && (s[i + 1] == '"' || s[i + 1] == '\'' || s[i + 1] == '`')) {
            const char q = s[i + 1];
            e = i + 2;
            while (e < n && s[e] != q) ++e;
            if (e < n) ++e;
            t.kind = K::Str;
            t.text = s.substr(i, e - i);
        } else if (isIdStart(c)) {
            while (e < n && isIdCont(static_cast<unsigned char>(s[e]))) ++e;
            t.kind = K::Word;
            t.text = s.substr(i, e - i);
        } else if (std::isdigit(c) || (c == '.' && i + 1 < n && std::isdigit(static_cast<unsigned char>(s[i + 1])) &&
                                       !(i > 0 && (isIdCont(static_cast<unsigned char>(s[i - 1])) || s[i - 1] == ')' || s[i - 1] == ']')))) {
            const bool radix = c == '0' && i + 1 < n && std::string("xXbBoO").find(s[i + 1]) != std::string::npos;
            if (radix) {
                e = i + 2;
                while (e < n && isIdCont(static_cast<unsigned char>(s[e]))) ++e;
            } else {
                bool seenDot = false;
                while (e < n) {
                    const char ch = s[e];
                    if (isIdCont(static_cast<unsigned char>(ch))) ++e;
                    else if (ch == '.' && !seenDot && e + 1 < n && std::isdigit(static_cast<unsigned char>(s[e + 1]))) { seenDot = true; ++e; }
                    else if ((ch == '+' || ch == '-') && e > i && (s[e - 1] == 'e' || s[e - 1] == 'E') && e + 1 < n &&
                             std::isdigit(static_cast<unsigned char>(s[e + 1]))) ++e;
                    else break;
                }
            }
            t.kind = K::Number;
            t.text = s.substr(i, e - i);
        } else {
            t.kind = K::Op;
            size_t len = 1;
            for (const char* o : kOps3) if (s.compare(i, 3, o) == 0) { len = 3; break; }
            if (len == 1) for (const char* o : kOps2) if (s.compare(i, 2, o) == 0) { len = 2; break; }
            e = i + len;
            t.text = s.substr(i, len);
        }

        t.end = e;
        t.endLine = line;
        for (size_t k = i; k < e; ++k) if (s[k] == '\n') ++t.endLine;
        if (!out.empty() && out.back().endLine == t.line) {
            t.gap = s.substr(out.back().end, i - out.back().end);
            t.firstOnLine = false;
        } else {
            t.firstOnLine = true;
        }
        line = t.endLine;
        i = e;
        out.push_back(std::move(t));
    }
    return out;
}

bool isUnaryKw(const std::string& w) {
    static const std::unordered_set<std::string> k{"return", "case", "throw", "await", "new", "delete", "typeof", "in", "yield", "else", "do"};
    return k.count(w) > 0;
}

bool isParenKw(const std::string& w) {
    static const std::unordered_set<std::string> k{"if", "while", "for", "switch", "return", "catch", "case", "throw", "await", "else", "do", "in", "yield"};
    return k.count(w) > 0;
}

void markGenerics(std::vector<Tok>& tk) {
    static const std::unordered_set<std::string> okOps{",", "*", "**", "|", "&", ".", "::", "[", "]", "(", ")", "=>", "...", ":"};
    static const std::unordered_set<std::string> afterOk{"(", ")", ",", ";", "{", ">", ">>", "=", "[", ".", "::", "|", "]", "&", "*", "}"};
    const size_t N = tk.size();
    for (size_t k = 0; k < N; ++k) {
        Tok& o = tk[k];
        if (o.kind != K::Op || o.text != "<" || o.role != R::None) continue;
        int depth = 1;
        std::vector<size_t> opens{k}, closes;
        bool ok = false;
        for (size_t j = k + 1; j < N && j < k + 80; ++j) {
            const Tok& x = tk[j];
            if (x.line != o.line || x.kind == K::Comment) break;
            if (x.kind == K::Op) {
                if (x.text == "<") { ++depth; opens.push_back(j); continue; }
                if (x.text == ">") { --depth; closes.push_back(j); if (depth == 0) { ok = true; break; } continue; }
                if (x.text == ">>") {
                    if (depth < 2) break;
                    depth -= 2;
                    closes.push_back(j);
                    if (depth == 0) { ok = true; break; }
                    continue;
                }
                if (!okOps.count(x.text)) break;
            } else if (x.kind != K::Word && x.kind != K::Number) {
                break;
            }
        }
        if (!ok) continue;
        const size_t j = closes.back();
        const Tok* prev = k > 0 ? &tk[k - 1] : nullptr;
        const Tok* nxt = j + 1 < N ? &tk[j + 1] : nullptr;
        const bool sameRowAfter = nxt && nxt->line == tk[j].endLine;
        const bool leading = o.firstOnLine &&
            (!prev || prev->kind == K::Comment || (prev->kind == K::Op && (prev->text == ";" || prev->text == "}" || prev->text == "{"))) &&
            tk[k + 1].kind == K::Word && nxt && nxt->kind == K::Word;
        const bool trailing = prev && prev->kind == K::Word && !o.firstOnLine && o.gap.empty() && !isUnaryKw(prev->text) &&
            (!sameRowAfter || (nxt->kind == K::Op && afterOk.count(nxt->text)));
        if (!leading && !trailing) continue;
        for (size_t x : opens) tk[x].role = R::GenOpen;
        for (size_t x : closes) tk[x].role = R::GenClose;
    }
}

void analyze(std::vector<Tok>& tk) {
    markGenerics(tk);
    const size_t N = tk.size();

    // Ternary `?` / `:` versus type colon.
    int q = 0;
    for (size_t k = 0; k < N; ++k) {
        Tok& t = tk[k];
        if (t.kind != K::Op) continue;
        if (t.text == ";" || t.text == "{" || t.text == "}") { q = 0; continue; }
        if (t.text == "?") {
            const Tok* nx = k + 1 < N ? &tk[k + 1] : nullptr;
            if (nx && nx->line == t.line && nx->kind == K::Op &&
                (nx->text == "," || nx->text == ")" || nx->text == ";" || nx->text == "=" || nx->text == "]" || nx->text == ">")) {
                t.role = R::Ptr;
            } else {
                t.role = R::Binary;
                ++q;
            }
        } else if (t.text == ":") {
            if (q > 0) { --q; t.role = R::Binary; }
            else t.role = R::TypeColon;
        }
    }

    static const std::unordered_set<std::string> binarySet{
        "=", "+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>=", "==", "!=", "<", "<=", ">", ">=", "<=>",
        "&&", "||", "^^", "|", "^", "<<", ">>", "??", "=>", "|>", "/", "%"};
    static const std::unordered_set<std::string> ptrNext{",", ")", "]", ";", "=", "{", "}", ">", ">>", "|"};

    auto operandEnd = [](const Tok& p) {
        if (p.kind == K::Word) return !isUnaryKw(p.text);
        if (p.kind == K::Number || p.kind == K::Str) return true;
        if (p.kind != K::Op) return false;
        return p.text == ")" || p.text == "]" || p.role == R::GenClose || p.role == R::Postfix;
    };

    for (size_t k = 0; k < N; ++k) {
        Tok& t = tk[k];
        if (t.kind != K::Op || t.role != R::None) continue;
        const std::string& x = t.text;
        const bool prevEnd = k > 0 && !t.firstOnLine && operandEnd(tk[k - 1]);
        if (x == "++" || x == "--") t.role = prevEnd ? R::Postfix : R::Unary;
        else if (x == "!") t.role = prevEnd ? R::Orig : R::Unary;
        else if (x == "~" || x == "@" || x == "#" || x == "$") t.role = R::Unary;
        else if (x == "+" || x == "-") t.role = prevEnd ? R::Binary : R::Unary;
        else if (x == "*" || x == "&" || x == "**") {
            const bool afterType = prevEnd && (tk[k - 1].kind == K::Word || tk[k - 1].role == R::GenClose || tk[k - 1].text == "]");
            const bool afterPtr = k > 0 && !t.firstOnLine && tk[k - 1].kind == K::Op && tk[k - 1].role == R::Ptr;
            size_t m = k + 1;
            while (m < N && tk[m].line == t.line && tk[m].kind == K::Op &&
                   (tk[m].text == "*" || tk[m].text == "&" || tk[m].text == "**")) ++m;
            const Tok* nx = (m < N && tk[m].line == t.line) ? &tk[m] : nullptr;
            const bool nextOk = !nx || nx->kind == K::Comment ||
                (nx->kind == K::Op && (ptrNext.count(nx->text) > 0 || nx->role == R::GenClose));
            t.role = ((afterType || afterPtr) && nextOk) ? R::Ptr : (prevEnd ? R::Binary : R::Unary);
        } else if (x == ".." || x == "...") t.role = R::Orig;
        else if (binarySet.count(x)) t.role = R::Binary;
    }
}

// Uses the statement ranges the parser reports for two things. Joins line breaks that fall inside one statement
// (useParser), and appends a missing `;` to simple statements (semicolons == Add; see Formatter.h).
// A break is joined only when the parser says both neighbouring tokens belong to the same statement, no
// `{` is open inside it (so struct/enum/class bodies and the gaps between body statements stay alone), and
// the break is not a deliberate wrap (after `,` `(` `[` `{` `;` or a binary operator, before a closer, a
// leading `&&` / `.`, or a `{` on its own line). Once one break in a statement was joined, the statement is
// treated as garbled and the wrap exceptions are lifted for the rest of it.
std::string applyParserEdits(const std::string& src, const std::vector<Tok>& tk, const FormatOptions& opt) {
    if (!opt.useParser && opt.semicolons != SemicolonStyle::Add) return src;
    std::vector<Parser::StatementRange> ranges;
    if (!parseStatementRanges(src, "<format>", ranges) || ranges.empty()) return src;
    const size_t N = tk.size();
    if (N < 2) return src;

    std::vector<size_t> lineStart{0};
    for (size_t i = 0; i < src.size(); ++i) if (src[i] == '\n') lineStart.push_back(i + 1);

    auto key = [](long long l, long long c) { return (static_cast<unsigned long long>(l) << 24) | static_cast<unsigned long long>(c); };
    std::unordered_map<unsigned long long, int> at;
    for (size_t i = 0; i < N; ++i) {
        const int l = tk[i].line;
        if (l < 1 || static_cast<size_t>(l) > lineStart.size()) continue;
        at[key(l, static_cast<long long>(tk[i].start - lineStart[l - 1]) + 1)] = static_cast<int>(i);
    }

    struct Rg { int s, e; bool simple; };
    std::vector<Rg> rs;
    for (const auto& r : ranges) {
        const auto a = at.find(key(r.startLine, r.startCol));
        const auto b = at.find(key(r.endLine, r.endCol));
        if (a == at.end() || b == at.end() || a->second > b->second) continue;   // unmatched: leave alone
        rs.push_back({a->second, b->second, r.simple});
    }
    if (rs.empty()) return src;
    std::sort(rs.begin(), rs.end(), [](const Rg& x, const Rg& y) { return x.s != y.s ? x.s < y.s : x.e > y.e; });

    std::vector<int> owner(N, -1);          // innermost statement range of each token
    for (size_t r = 0; r < rs.size(); ++r)
        for (int i = rs[r].s; i <= rs[r].e; ++i) owner[i] = static_cast<int>(r);

    std::vector<int> depth(N + 1, 0);       // open `{` before token i
    for (size_t i = 0; i < N; ++i) {
        depth[i + 1] = depth[i];
        if (tk[i].kind == K::Op) {
            if (tk[i].text == "{") ++depth[i + 1];
            else if (tk[i].text == "}") --depth[i + 1];
        }
    }

    static const std::unordered_set<std::string> noJoinAfter{"{", "}", ";", ",", "(", "["};
    static const std::unordered_set<std::string> noJoinBefore{"}", ")", "]"};
    static const std::unordered_set<std::string> contStart{"&&", "||", ".", "?.", "?", "??", "->", "|>"};

    struct Edit { size_t a, b; std::string r; };
    std::vector<Edit> edits;
    bool chain = false;
    for (size_t k = 1; k < N; ++k) {
        const Tok& a = tk[k - 1];
        const Tok& b = tk[k];
        if (!b.firstOnLine) continue;

        bool join = opt.useParser && a.kind != K::Comment && b.kind != K::Comment && owner[k - 1] >= 0 && owner[k - 1] == owner[k] &&
                    depth[k] - depth[rs[owner[k]].s] == 0;
        if (join) {
            const std::string gap = src.substr(a.end, b.start - a.end);
            if (std::count(gap.begin(), gap.end(), '\n') != 1) join = false;          // blank line: deliberate
        }
        if (join && a.kind == K::Op && noJoinAfter.count(a.text)) join = false;
        if (join && b.kind == K::Op && noJoinBefore.count(b.text)) join = false;
        if (join && !chain) {
            if (a.kind == K::Op && a.role == R::Binary) join = false;               // wrapped after an operator
            if (b.kind == K::Op && (b.role == R::Binary || contStart.count(b.text))) join = false;
            if (b.kind == K::Op && b.text == "{") join = false;                      // brace on its own line
        }
        if (join) { edits.push_back({a.end, b.start, " "}); chain = true; }
        else chain = false;
    }

    if (opt.semicolons == SemicolonStyle::Add) {
        static const std::unordered_set<std::string> noEnd{";", "}", "{", ",", "(", "[", ":"};
        static const std::unordered_set<std::string> noNext{"else", "catch", "finally", "while"};
        std::unordered_set<size_t> done;
        for (const auto& r : rs) {
            if (!r.simple) continue;
            const Tok& e = tk[r.e];
            if (e.kind == K::Comment) continue;
            if (e.kind == K::Op && noEnd.count(e.text)) continue;
            size_t j = static_cast<size_t>(r.e) + 1;
            while (j < N && tk[j].kind == K::Comment) ++j;
            if (j < N) {
                const Tok& n = tk[j];
                if (!n.firstOnLine) continue;                                    // not the last thing on its line
                if (n.kind == K::Word && noNext.count(n.text)) continue;        // `else` / `catch` / ... belongs to this statement
            }
            if (!done.insert(e.end).second) continue;                            // nested statements can share an end
            edits.push_back({e.end, e.end, ";"});
        }
    }
    if (edits.empty()) return src;

    std::sort(edits.begin(), edits.end(), [](const Edit& x, const Edit& y) { return x.a < y.a; });
    std::string out = src;
    for (auto it = edits.rbegin(); it != edits.rend(); ++it) out.replace(it->a, it->b - it->a, it->r);
    return out;
}

// A line that starts with `=>` right after a `)` is pulled up onto the `)` line.
std::set<int> joinArrows(std::vector<Tok>& tk) {
    std::set<int> dropped;
    for (size_t k = 1; k < tk.size(); ++k) {
        Tok& t = tk[k];
        const Tok& p = tk[k - 1];
        if (!(t.kind == K::Op && t.text == "=>" && t.firstOnLine && p.kind == K::Op && p.text == ")")) continue;
        const int oldLine = t.line, newLine = p.endLine;
        dropped.insert(oldLine);
        for (size_t m = k; m < tk.size() && tk[m].line == oldLine; ++m) {
            tk[m].endLine = newLine + (tk[m].endLine - tk[m].line);
            tk[m].line = newLine;
        }
        t.firstOnLine = false;
        t.gap = " ";
    }
    return dropped;
}

// -1 = keep the original gap, 0 = no space, 1 = one space.
int spaceBetween(const Tok& p, const Tok& c, int& can) {
    const bool pOp = p.kind == K::Op, cOp = c.kind == K::Op;
    const std::string& pt = p.text;
    const std::string& ct = c.text;

    if (c.kind == K::Comment) return c.gap.empty() ? 1 : -1;
    if (p.kind == K::Comment) return -1;

    // `T can <op> (...)`: operator names are left exactly as written.
    if (can == 1) {
        if (cOp && ct == "(") can = 0;
        return -1;
    }
    if (p.kind == K::Word && pt == "can" && cOp) {
        static const std::unordered_set<std::string> no{"=", ",", ";", ")", "]", "}", ".", "::", "?.", "->", ":", "(", "{"};
        if (!no.count(ct)) { can = 1; return -1; }
    }

    if ((pOp && (pt == ".." || pt == "...")) || (cOp && (ct == ".." || ct == "..."))) return -1;

    if (cOp && (ct == "," || ct == ";")) return 0;
    if (pOp && pt == ",") return (cOp && (ct == ")" || ct == "]")) ? 0 : 1;
    if (pOp && pt == ";") return (cOp && ct == ")") ? 0 : 1;

    static const std::unordered_set<std::string> access{".", "?.", "::", "->", "-->"};
    if (cOp && access.count(ct)) return 0;
    if (pOp && access.count(pt)) return 0;

    if (pOp && (pt == "(" || pt == "[")) return 0;
    if (cOp && (ct == ")" || ct == "]")) return 0;

    if (pOp && p.role == R::Unary) return 0;
    if ((pOp && p.role == R::Orig) || (cOp && c.role == R::Orig)) return -1;

    if (cOp && ct == "(") {
        if (p.kind == K::Word) return isParenKw(pt) ? 1 : 0;
        if (p.kind == K::Str || p.kind == K::Number) return 0;
        if (pOp && (pt == ")" || pt == "]" || p.role == R::GenClose)) return 0;
        return 1;
    }
    if (cOp && ct == "[") {
        if (p.kind == K::Word) return isParenKw(pt) ? 1 : 0;
        if (p.kind == K::Str) return 0;
        if (pOp && (pt == ")" || pt == "]" || p.role == R::GenClose)) return 0;
        return 1;
    }

    if (pOp && pt == "{") return (cOp && ct == "}") ? 0 : 1;
    if (cOp && (ct == "}" || ct == "{")) return 1;

    if (cOp && c.role == R::GenOpen) return 0;
    if (pOp && p.role == R::GenOpen) return 0;
    if (cOp && c.role == R::GenClose) return 0;

    if (cOp && (c.role == R::Ptr || c.role == R::Postfix || c.role == R::TypeColon)) return 0;
    if (cOp && c.role == R::Binary) return 1;
    if (pOp && p.role == R::Binary) return 1;
    return 1;
}

// Moves the generic parameters of top-level free functions between `function f<T>(` and `<T>\nfunction f(`.
std::string reorderGenerics(const std::string& s, const std::vector<Tok>& tk, GenericsStyle style, const std::string& eol) {
    struct Edit { size_t a, b; std::string r; };
    std::vector<Edit> edits;
    const size_t N = tk.size();
    int br = 0, pa = 0;

    auto prevOk = [&](size_t k) {
        if (k == 0) return true;
        const Tok& p = tk[k - 1];
        return p.kind == K::Comment || (p.kind == K::Op && (p.text == ";" || p.text == "}" || p.text == "{"));
    };
    auto matchClose = [&](size_t k) -> size_t {
        int d = 0;
        for (size_t j = k; j < N; ++j) {
            if (tk[j].line != tk[k].line) break;
            if (tk[j].role == R::GenOpen && tk[j].text == "<") ++d;
            else if (tk[j].role == R::GenClose) {
                d -= tk[j].text == ">>" ? 2 : 1;
                if (d <= 0) return d == 0 ? j : N;
            }
        }
        return N;
    };
    auto isFn = [](const Tok& t) { return t.kind == K::Word && (t.text == "function" || t.text == "fn"); };

    for (size_t k = 0; k < N; ++k) {
        const Tok& t = tk[k];
        const bool depth0 = br == 0 && pa == 0;
        if (depth0 && t.firstOnLine && style == GenericsStyle::Leading && isFn(t) && k + 2 < N && tk[k + 1].kind == K::Word &&
            tk[k + 2].role == R::GenOpen && tk[k + 2].gap.empty() && tk[k + 2].line == t.line && prevOk(k)) {
            const size_t c = matchClose(k + 2);
            if (c + 1 < N && tk[c + 1].text == "(") {
                const std::string gen = s.substr(tk[k + 2].start, tk[c].end - tk[k + 2].start);
                edits.push_back({t.start, tk[c].end, gen + eol + t.text + " " + tk[k + 1].text});
            }
        }
        if (depth0 && t.firstOnLine && style == GenericsStyle::Trailing && t.role == R::GenOpen && t.text == "<" && prevOk(k)) {
            const size_t c = matchClose(k);
            if (c + 3 < N && isFn(tk[c + 1]) && tk[c + 2].kind == K::Word && tk[c + 3].text == "(") {
                const std::string gen = s.substr(t.start, tk[c].end - t.start);
                edits.push_back({t.start, tk[c + 2].end, tk[c + 1].text + " " + tk[c + 2].text + gen});
            }
        }
        if (t.kind == K::Op) {
            if (t.text == "{") ++br;
            else if (t.text == "}") br = std::max(0, br - 1);
            else if (t.text == "(" || t.text == "[") ++pa;
            else if (t.text == ")" || t.text == "]") pa = std::max(0, pa - 1);
        }
    }

    std::sort(edits.begin(), edits.end(), [](const Edit& x, const Edit& y) { return x.a > y.a; });
    std::string out = s;
    for (const auto& e : edits) out.replace(e.a, e.b - e.a, e.r);
    return out;
}

struct Br {
    char ch = 0;
    int line = 0;
    bool isSwitch = false;
    bool inCase = false;
    std::string head;
    bool headPrevCB = false;
};

std::string formatImpl(const std::string& input, const FormatOptions& opt) {
    std::string src = input;
    std::string bom;
    if (src.size() >= 3 && static_cast<unsigned char>(src[0]) == 0xEF && static_cast<unsigned char>(src[1]) == 0xBB &&
        static_cast<unsigned char>(src[2]) == 0xBF) {
        bom = src.substr(0, 3);
        src.erase(0, 3);
    }
    std::string eol = "\n";
    {
        const size_t p = src.find('\n');
        if (p != std::string::npos && p > 0 && src[p - 1] == '\r') eol = "\r\n";
    }

    if (opt.useParser || opt.semicolons == SemicolonStyle::Add) {
        std::vector<Tok> t0 = scan(src);
        analyze(t0);
        src = applyParserEdits(src, t0, opt);
    }

    std::vector<Tok> toks = scan(src);
    analyze(toks);
    if (opt.generics != GenericsStyle::Keep) {
        const std::string r = reorderGenerics(src, toks, opt.generics, eol);
        if (r != src) {
            src = r;
            toks = scan(src);
            analyze(toks);
        }
    }
    const std::set<int> dropped = joinArrows(toks);

    std::vector<std::string> lines;
    {
        size_t a = 0;
        while (true) {
            const size_t p = src.find('\n', a);
            std::string l = p == std::string::npos ? src.substr(a) : src.substr(a, p - a);
            if (!l.empty() && l.back() == '\r') l.pop_back();
            lines.push_back(std::move(l));
            if (p == std::string::npos) break;
            a = p + 1;
        }
    }
    const int nLines = static_cast<int>(lines.size());
    std::vector<std::vector<int>> rows(nLines + 2);
    std::vector<char> verbatim(nLines + 2, 0);
    for (int i = 0; i < static_cast<int>(toks.size()); ++i) {
        const Tok& t = toks[i];
        if (t.line <= nLines) rows[t.line].push_back(i);
        for (int l = t.line + 1; l <= t.endLine && l <= nLines; ++l) verbatim[l] = 1;
    }

    std::vector<Br> st;
    std::string lastHead;
    bool lastHeadPrevCB = false;
    bool pendingBody = false;
    int bodyLevel = 0;
    bool prevEndsCont = false;
    int blank = 0;
    std::vector<std::string> out;

    auto pushBr = [&](char ch, int idx, int ln) {
        Br b;
        b.ch = ch;
        b.line = ln;
        if (ch == '(' || ch == '[') {
            if (idx > 0 && toks[idx - 1].kind == K::Word) {
                b.head = toks[idx - 1].text;
                if (idx > 1 && toks[idx - 2].kind == K::Op && toks[idx - 2].text == "}") b.headPrevCB = true;
            }
        } else if (ch == '{') {
            if (idx > 0 && toks[idx - 1].kind == K::Op && toks[idx - 1].text == ")" && lastHead == "switch") b.isSwitch = true;
        }
        st.push_back(b);
    };
    auto closeBr = [&](char ch) {
        const char open = ch == '}' ? '{' : ch == ')' ? '(' : '[';
        for (int e = static_cast<int>(st.size()) - 1; e >= 0; --e) {
            if (st[e].ch == open) {
                if (ch == ')') { lastHead = st[e].head; lastHeadPrevCB = st[e].headPrevCB; }
                st.resize(e);
                return;
            }
        }
    };
    auto isCloser = [&](const Tok& t) { return t.kind == K::Op && (t.text == "}" || t.text == ")" || t.text == "]"); };
    auto track = [&](int idx, int ln) {
        const Tok& t = toks[idx];
        if (t.kind != K::Op) return;
        if (t.text == "{" || t.text == "(" || t.text == "[") pushBr(t.text[0], idx, ln);
        else if (isCloser(t)) closeBr(t.text[0]);
    };
    auto parenAfterBrace = [&]() {
        for (int e = static_cast<int>(st.size()) - 1; e >= 0 && st[e].ch != '{'; --e) return true;
        return false;
    };

    for (int ln = 1; ln <= nLines; ++ln) {
        const std::vector<int>& row = rows[ln];
        if (row.empty()) {
            if (dropped.count(ln)) continue;
            if (verbatim[ln]) { out.push_back(lines[ln - 1]); blank = 0; continue; }
            ++blank;
            if (blank <= opt.maxBlankLines) out.push_back("");
            continue;
        }
        if (verbatim[ln]) {
            for (int idx : row) track(idx, ln);
            out.push_back(lines[ln - 1]);
            blank = 0;
            continue;
        }

        const Tok& first = toks[row[0]];
        size_t j = 0;
        while (j < row.size() && isCloser(toks[row[j]])) { closeBr(toks[row[j]].text[0]); ++j; }

        if (first.kind == K::Word && first.text == "else") { pendingBody = false; bodyLevel = 0; }

        int innermost = -1;
        for (int e = static_cast<int>(st.size()) - 1; e >= 0; --e) if (st[e].ch == '{') { innermost = e; break; }
        bool label = false;
        if (first.kind == K::Word && innermost >= 0 && st[innermost].isSwitch) {
            if (first.text == "case") label = true;
            else if (first.text == "default" && row.size() > 1 && toks[row[1]].text == ":") label = true;
        }

        int braces = 0, switchExtra = 0;
        for (const auto& e : st) if (e.ch == '{') { ++braces; if (e.isSwitch && e.inCase) ++switchExtra; }
        if (label && st[innermost].inCase) --switchExtra;

        std::set<int> hangLines;
        for (int e = static_cast<int>(st.size()) - 1; e >= 0 && st[e].ch != '{'; --e)
            if (st[e].line < ln) hangLines.insert(st[e].line);
        const int hang = static_cast<int>(hangLines.size());

        static const std::unordered_set<std::string> contStart{"&&", "||", ".", "?.", "?", "??", "->", "|>"};
        const bool startsCont = first.kind == K::Op && contStart.count(first.text) > 0;
        const bool isCont = (prevEndsCont || startsCont) && hang == 0;

        int bodyExtra = bodyLevel;
        if (pendingBody && !(first.kind == K::Op && first.text == "{")) bodyExtra = bodyLevel + 1;

        const int indent = (braces + switchExtra + hang + (isCont ? 1 : 0) + bodyExtra) * opt.indentWidth;
        if (label) st[innermost].inCase = true;

        std::string text(static_cast<size_t>(indent), ' ');
        int can = 0;
        for (size_t q = 0; q < row.size(); ++q) {
            const Tok& c = toks[row[q]];
            if (q > 0) {
                const int sp = spaceBetween(toks[row[q - 1]], c, can);
                if (sp == 1) text += ' ';
                else if (sp == -1) text += c.gap;
            }
            std::string tx = c.text;
            if (c.endLine > c.line) {
                const size_t nl = tx.find('\n');
                if (nl != std::string::npos) tx = tx.substr(0, nl);
                while (!tx.empty() && (tx.back() == '\r' || tx.back() == ' ' || tx.back() == '\t')) tx.pop_back();
            }
            text += tx;
        }
        out.push_back(text);
        blank = 0;

        for (size_t q = j; q < row.size(); ++q) track(row[q], ln);

        // State for the next line.
        int lastIdx = -1;
        for (int q = static_cast<int>(row.size()) - 1; q >= 0; --q)
            if (toks[row[q]].kind != K::Comment) { lastIdx = row[q]; break; }
        if (lastIdx < 0) continue;   // comment-only line: leaves the state alone
        const Tok& lt = toks[lastIdx];

        bool pending = false;
        if (lt.kind == K::Op && lt.text == ")" && !parenAfterBrace() &&
            (lastHead == "if" || lastHead == "for" || (lastHead == "while" && !lastHeadPrevCB))) pending = true;
        if (lt.kind == K::Word && (lt.text == "else" || lt.text == "do")) pending = true;
        if (pending) { pendingBody = true; bodyLevel = bodyExtra; }
        else { pendingBody = false; bodyLevel = 0; }

        prevEndsCont = lt.kind == K::Op &&
            ((lt.role == R::Binary && lt.text != "=>") || lt.text == "." || lt.text == "?." || lt.text == "->");
    }

    while (!out.empty() && out.back().empty()) out.pop_back();
    std::string result;
    for (const auto& l : out) { result += l; result += '\n'; }
    if (eol == "\r\n") {
        std::string crlf;
        crlf.reserve(result.size() + result.size() / 20);
        for (char ch : result) { if (ch == '\n') crlf += '\r'; crlf += ch; }
        result.swap(crlf);
    }
    return bom + result;
}

std::string readAll(const fs::path& p, bool& ok) {
    std::ifstream in(p, std::ios::binary);
    if (!in) { ok = false; return {}; }
    std::ostringstream ss;
    ss << in.rdbuf();
    ok = true;
    return ss.str();
}

std::string lowerGeneric(const fs::path& p) {
    std::string s = p.lexically_normal().generic_string();
    for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

bool isInside(const fs::path& p, const fs::path& base) {
    std::string a = lowerGeneric(p), b = lowerGeneric(base);
    if (!b.empty() && b.back() != '/') b += '/';
    return a.rfind(b, 0) == 0;
}

fs::path canon(const fs::path& p) {
    std::error_code ec;
    fs::path c = fs::weakly_canonical(p, ec);
    return ec ? p.lexically_normal() : c;
}

} // namespace

std::string formatSource(const std::string& source, const FormatOptions& options) {
    return formatImpl(source, options);
}

int runFormatCli(int argc, char* argv[], const std::vector<std::string>& skipDirs) {
    try {
        FormatOptions opt;
        bool check = false, write = false;
        std::vector<std::string> paths;
        std::string rootFile;

        for (int i = 1; i < argc; ++i) {
            const std::string a = argv[i];
            if (a == "--format") {
                while (i + 1 < argc && (argv[i + 1][0] != '-' || std::string(argv[i + 1]) == "-")) paths.push_back(argv[++i]);
            } else if (a == "--format-all") {
                if (i + 1 >= argc || argv[i + 1][0] == '-') { std::cerr << "--format-all needs a root file, e.g. --format-all main.os\n"; return 2; }
                rootFile = argv[++i];
            } else if (a == "--semicolons") {
                if (i + 1 >= argc) { std::cerr << "--semicolons needs keep or add\n"; return 2; }
                const std::string v = argv[++i];
                if (v == "keep") opt.semicolons = SemicolonStyle::Keep;
                else if (v == "add") opt.semicolons = SemicolonStyle::Add;
                else if (v == "remove") { std::cerr << "--semicolons remove is not supported yet: without a ';' a line starting with ( [ + - * or & can continue the previous statement. Use keep or add.\n"; return 2; }
                else { std::cerr << "--semicolons: expected keep or add, got '" << v << "'\n"; return 2; }
            } else if (a == "--no-parser") {
                opt.useParser = false;
            } else if (a == "--check") {
                check = true;
            } else if (a == "--write") {
                write = true;
            } else if (a == "--generics") {
                if (i + 1 >= argc) { std::cerr << "--generics needs keep, leading or trailing\n"; return 2; }
                const std::string v = argv[++i];
                if (v == "keep") opt.generics = GenericsStyle::Keep;
                else if (v == "leading") opt.generics = GenericsStyle::Leading;
                else if (v == "trailing") opt.generics = GenericsStyle::Trailing;
                else { std::cerr << "--generics: expected keep, leading or trailing, got '" << v << "'\n"; return 2; }
            } else if (a[0] != '-' || a == "-") {
                paths.push_back(a);   // paths may appear anywhere, e.g. --format --write file.os
            } else {
                std::cerr << "--format: unknown option '" << a << "'. Valid: --check, --write, --no-parser, --semicolons <keep|add>, --generics <keep|leading|trailing>\n";
                return 2;
            }
        }
        if (paths.empty() && rootFile.empty()) {
            std::cerr << "Usage: --format <files or folders...> | --format-all <root.os>  [--check] [--write] [--no-parser] [--semicolons keep|add] [--generics keep|leading|trailing]\n";
            return 2;
        }

        std::vector<fs::path> files;
        std::set<std::string> seen;
        auto addFile = [&](const fs::path& p) {
            if (seen.insert(lowerGeneric(canon(p))).second) files.push_back(p);
        };
        static const std::set<std::string> skipNames{".git", "node_modules", ".vscode", ".omniscript", "bin", "obj", "esp", "out", "dist", "build"};
        bool useStdin = false;

        for (const auto& p : paths) {
            if (p == "-") { useStdin = true; continue; }
            std::error_code ec;
            if (!fs::exists(p, ec)) { std::cerr << "--format: '" << p << "' does not exist.\n"; return 2; }
            if (fs::is_directory(p, ec)) {
                fs::recursive_directory_iterator it(p, fs::directory_options::skip_permission_denied, ec), end;
                for (; it != end && !ec; it.increment(ec)) {
                    std::error_code e2;
                    if (it->is_directory(e2)) {
                        if (skipNames.count(it->path().filename().string())) it.disable_recursion_pending();
                        continue;
                    }
                    if (it->is_regular_file(e2) && it->path().extension() == ".os") addFile(it->path());
                }
            } else {
                addFile(p);
            }
        }

        if (!rootFile.empty()) {
            std::error_code ec;
            if (!fs::is_regular_file(rootFile, ec)) { std::cerr << "--format-all: '" << rootFile << "' is not a file.\n"; return 2; }
            const fs::path root = canon(fs::absolute(rootFile, ec));
            fs::path proj = root.parent_path();
            for (fs::path d = proj;; d = d.parent_path()) {
                if (fs::exists(d / "omni.json", ec)) { proj = d; break; }
                if (d == d.parent_path()) break;
            }
            std::vector<fs::path> skips;
            for (const auto& d : skipDirs) if (!d.empty()) skips.push_back(canon(d));

            auto resolve = [&](const fs::path& importerDir, const std::string& p, bool isImport) -> fs::path {
                std::vector<fs::path> bases{importerDir, fs::current_path(ec)};
                if (isImport) for (fs::path d = importerDir; d != d.parent_path();) { d = d.parent_path(); bases.push_back(d); }
                for (const auto& b : bases) {
                    fs::path c = b / p;
                    if (fs::is_regular_file(c, ec)) return canon(c);
                    if (!fs::path(p).has_extension()) {
                        fs::path c2 = b / (p + ".os");
                        if (fs::is_regular_file(c2, ec)) return canon(c2);
                    }
                }
                return {};
            };

            std::deque<fs::path> queue{root};
            std::set<std::string> visited{lowerGeneric(root)};
            while (!queue.empty()) {
                const fs::path cur = queue.front();
                queue.pop_front();
                addFile(cur);
                bool ok = false;
                const std::string text = readAll(cur, ok);
                if (!ok) continue;
                const auto tk = scan(text);
                for (size_t k = 1; k < tk.size(); ++k) {
                    if (tk[k].kind != K::Str || tk[k - 1].kind != K::Word) continue;
                    const std::string& w = tk[k - 1].text;
                    if (w != "include" && w != "import" && w != "from") continue;
                    if (tk[k].text.size() < 2) continue;
                    const std::string p = tk[k].text.substr(1, tk[k].text.size() - 2);
                    if (p.rfind("std/", 0) == 0 || p.rfind("std.", 0) == 0 || p.rfind("standard/", 0) == 0) continue;
                    const fs::path r = resolve(cur.parent_path(), p, w != "include");
                    if (r.empty() || !isInside(r, proj)) continue;
                    bool skipped = false;
                    for (const auto& s : skips) if (isInside(r, s)) { skipped = true; break; }
                    if (skipped) continue;
                    if (visited.insert(lowerGeneric(r)).second) queue.push_back(r);
                }
            }
        }

        int changed = 0, checked = 0;
        bool failed = false;
        const bool printContent = !check && !write;

        if (useStdin) {
            std::ostringstream ss;
            ss << std::cin.rdbuf();
            const std::string res = formatImpl(ss.str(), opt);
            std::string plain;
            for (char c : res) if (c != '\r') plain += c;
            std::cout << plain;
            ++checked;
            if (res != ss.str()) ++changed;
        }

        for (const auto& f : files) {
            bool ok = false;
            const std::string text = readAll(f, ok);
            if (!ok) { std::cerr << "cannot read " << f.string() << "\n"; failed = true; continue; }
            const std::string res = formatImpl(text, opt);
            ++checked;
            const bool differs = res != text;
            if (differs) ++changed;
            if (printContent) {
                if (files.size() + (useStdin ? 1 : 0) > 1) std::cout << "==> " << f.string() << " <==\n";
                std::string plain;
                for (char c : res) if (c != '\r') plain += c;
                std::cout << plain;
            } else if (differs) {
                if (write) {
                    std::ofstream o(f, std::ios::binary | std::ios::trunc);
                    if (!o) { std::cerr << "cannot write " << f.string() << "\n"; failed = true; continue; }
                    o << res;
                    std::cout << "formatted: " << f.string() << "\n";
                } else {
                    std::cout << "would change: " << f.string() << "\n";
                }
            }
        }

        std::cerr << checked << " file(s) checked, " << changed << (write && !check ? " changed" : " would change") << "\n";
        if (failed) return 2;
        if (check && changed > 0) return 1;
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "--format failed: " << e.what() << "\n";
        return 2;
    }
}

} // namespace Omniscript