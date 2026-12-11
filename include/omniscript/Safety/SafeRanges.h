// include\omniscript\SafeRanges.h
#pragma once
// Integer ranges of loop counters and of `let`s built from them, for --safety-check's array-bounds check.
// ForLoop::express opens a frame for the counter of a counted loop (`for (let i = a; i < b; i = i + 1)`);
// AssignVariable::express records `let` values inside a frame and forgets any variable that is reassigned.
// IndexAccess asks rangeOf(index): an index proven to lie inside the array is not reported, one that can
// leave it is reported once per loop with the reachable values, and only guesses fall back to "might be".
// Works on AST nodes, like SafeConstant.h. Only active while SafeRegions::checkEverything() is on.

#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Safety/SafeConstant.h>
#include <algorithm>
#include <cctype>
#include <cstdint>
#include <limits>
#include <memory>
#include <set>
#include <string>
#include <tuple>
#include <vector>

namespace Omniscript {
namespace SafeRanges {

struct Range {
    bool known = false;
    int64_t lo = 0, hi = 0;
};

inline Range exact(int64_t v) { return {true, v, v}; }
inline Range span(int64_t lo, int64_t hi) { return {true, std::min(lo, hi), std::max(lo, hi)}; }

// Where a counted loop's limit literal sits, so a quick fix can change it to the array's size.
struct Limit {
    bool literal = false;     // the limit is an integer literal in the source
    bool inclusive = false;   // `<=` rather than `<`
    FileSpan at;              // span of that literal
    int64_t value = 0;
};

struct Entry {
    std::string name;
    Range range;
    size_t frame = 0;
    Limit limit;              // set for loop counters only
};

// A range an `if` condition guarantees inside its body, keyed by the expression's AST text:
// `if (i < 6)` gives `i` an upper bound, `if ((o & m) + 1 < n)` bounds `(o & m) + 1`.
struct Fact {
    std::string key;
    bool hasLo = false, hasHi = false;
    int64_t lo = 0, hi = 0;
};

// Unbounded uses of one variable inside one block (`GIO[8 + 2 * b]`, `GIO[19 + 4 * b]`, ...), reported
// together when the block ends: one warning at the first use, with the range of the variable that keeps
// every use in bounds, instead of one warning per use.
struct Group {
    size_t block = 0;
    std::string file, name;
    FileSpan first;
    size_t uses = 0;
    bool hasLo = false, hasHi = false;
    int64_t lo = 0, hi = 0;               // allowed values of `name` so far
    std::set<std::string> arrays;
};

// A group that bounds a parameter of the function being checked. Instead of a warning inside the function it's
// kept as a precondition and settled at the end of the run against every call site (resolveCallerPreconditions).
// A parameter that is only passed on to another function's bounded parameter becomes a (derived) precondition too.
struct Precondition {
    std::string func, display, param;   // mangled name, name to show, parameter
    size_t index = 0;                   // position in the call's arguments
    Group group;                        // the requirement (name, range, arrays, first use)
    bool derived = false;               // only inherited from a function this one calls
    std::string via;                    // ...which one
};

// What an argument is in terms of the calling function's own parameter: `p`, `p + 2`, `2 * p`.
struct ParamForm {
    bool ok = false;
    std::string param;
    size_t index = 0;                   // the parameter's position in the caller's signature
    int64_t a = 0, c = 0;               // argument = a * param + c
};

// One call of a function: the range of each positional argument as the caller knows it.
struct CallSite {
    std::string func;
    std::vector<Range> args;
    std::vector<ParamForm> forms;
    std::string inFunc, inDisplay;      // the function the call sits in ("" at top level)
    bool inVisible = false;             // ...and all of its callers are visible
    FileSpan at;
};

// A counter that starts at a known value and only goes up, with the (unknown) limit it counts to.
struct Floor {
    std::string name;
    int64_t start = 0;
    std::shared_ptr<Statement> limit;   // `i < limit` / `i <= limit`, when the condition has that shape
    bool inclusive = false;
};

struct State {
    std::vector<Group> groups;
    // The function whose body is being checked (set by FunctionScope), if its callers can all be seen.
    std::string func, display;
    std::vector<std::string> params;
    bool callersVisible = false;
    std::set<std::string> assigned;                 // parameters reassigned inside the body
    std::vector<Precondition> preconditions;
    std::vector<CallSite> calls;
    std::set<std::string> escaped;                  // address taken: callable from places the check can't see
    std::set<std::string> reassigned;               // "func\x1fparam": a parameter overwritten inside its function
    std::vector<Floor> floors;   // counters of loops that start at a known value and only go up
    std::vector<size_t> blocks;      // open block ids, innermost last
    size_t nextBlock = 1;
    std::vector<Fact> facts;
    std::vector<Entry> entries;
    std::vector<size_t> frames;     // open frame ids, innermost last
    size_t nextFrame = 1;
    std::set<std::tuple<std::string, size_t, std::string, uint64_t>> reported;   // file, frame, index, size
};

inline State& state() {
    static State s;
    return s;
}

inline bool active() { return !state().frames.empty(); }
inline size_t currentFrame() { return state().frames.empty() ? 0 : state().frames.back(); }

inline const Entry* find(const std::string& name) {
    auto& e = state().entries;
    for (auto it = e.rbegin(); it != e.rend(); ++it)
        if (it->name == name) return &*it;
    return nullptr;
}

// ---- interval arithmetic ----
namespace detail {
constexpr int64_t kLimit = int64_t(1) << 40;   // past this, give up instead of reasoning about overflow
inline bool sane(const Range& r) { return r.known && r.lo > -kLimit && r.hi < kLimit; }
}

inline Range rangeOf(const std::shared_ptr<Statement>& s, int depth = 0);

// Integer width and signedness of a cast's target, from its name (u8, i32, int, UInt16, ...).
inline bool castBounds(const std::string& name, int64_t& lo, int64_t& hi) {
    std::string n;
    for (char c : name) n += static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    if (n.find("float") != std::string::npos || n.find("double") != std::string::npos ||
        n.find("f32") != std::string::npos || n.find("f64") != std::string::npos) return false;
    const bool isUnsigned = !n.empty() && (n[0] == 'u' || n.rfind("uint", 0) == 0);
    int bits = 0;
    for (int b : {8, 16, 32, 64})
        if (n.find(std::to_string(b)) != std::string::npos) { bits = b; break; }
    if (!bits) {
        if (n == "int" || n == "uint") bits = 32;
        else if (n == "long" || n == "ulong" || n == "usize" || n == "isize") bits = 64;
        else return false;
    }
    if (bits >= 48) { lo = -detail::kLimit; hi = detail::kLimit; return true; }   // wide enough: no wrap
    lo = isUnsigned ? 0 : -(int64_t(1) << (bits - 1));
    hi = isUnsigned ? (int64_t(1) << bits) - 1 : (int64_t(1) << (bits - 1)) - 1;
    return true;
}

inline Range rangeOfRaw(const std::shared_ptr<Statement>& s, int depth) {
    using detail::sane;
    if (!s || depth > 24) return {};
    if (auto cast = std::dynamic_pointer_cast<ASTCast>(s)) {
        // A value that fits the target keeps its range; one that might wrap is only known to be in the type.
        int64_t lo = 0, hi = 0;
        if (!cast->getType() || !castBounds(cast->getType()->toString(), lo, hi)) return {};
        Range r = rangeOf(cast->getValue(), depth + 1);
        if (sane(r) && r.lo >= lo && r.hi <= hi) return r;
        if (hi - lo <= 65535) return span(lo, hi);   // u8/u16 etc.; wider casts say too little to report
        return {};
    }
    int64_t k = 0;
    if (safeConstant(s, k)) return exact(k);
    if (auto var = std::dynamic_pointer_cast<GetVariable>(s)) {
        const Entry* e = find(var->getName());
        return e ? e->range : Range{};
    }
    if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(s)) {
        if (un->getPosition() == ASTUnaryExpression::Position::Prefix &&
            un->getOperator().getType() == TokenTypes::Minus) {
            Range r = rangeOf(un->getOperand(), depth + 1);
            return sane(r) ? span(-r.hi, -r.lo) : Range{};
        }
        return {};
    }
    auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(s);
    if (!bin) return {};
    const auto op = bin->getOperator().getType();
    Range a = rangeOf(bin->getLeft(), depth + 1);
    Range b = rangeOf(bin->getRight(), depth + 1);

    // `x % n` and `x & mask` are bounded by the right side even when x is unknown.
    if (op == TokenTypes::Modulo && sane(b) && b.lo == b.hi && b.lo > 0) {
        const int64_t n = b.lo;
        if (sane(a) && a.lo >= 0) return span(0, std::min(a.hi, n - 1));
        return span(-(n - 1), n - 1);   // sign of x unknown: C-style remainder keeps the sign of x
    }
    if (op == TokenTypes::BitwiseAnd) {
        if (sane(b) && b.lo >= 0) return span(0, b.hi);
        if (sane(a) && a.lo >= 0) return span(0, a.hi);
        return {};
    }
    if (!sane(a) || !sane(b)) return {};
    switch (op) {
        case TokenTypes::Plus:  return span(a.lo + b.lo, a.hi + b.hi);
        case TokenTypes::Minus: return span(a.lo - b.hi, a.hi - b.lo);
        case TokenTypes::Multiply: {
            const int64_t c[4] = {a.lo * b.lo, a.lo * b.hi, a.hi * b.lo, a.hi * b.hi};
            return span(*std::min_element(c, c + 4), *std::max_element(c, c + 4));
        }
        case TokenTypes::Divide:
        case TokenTypes::FloorDivide:
            if (b.lo == b.hi && b.lo > 0) {
                if (a.lo >= 0) return span(a.lo / b.lo, a.hi / b.lo);
                return span(-(std::max(-a.lo, a.hi) / b.lo) - 1, std::max(-a.lo, a.hi) / b.lo);
            }
            return {};
        default: return {};
    }
}

inline Range rangeOf(const std::shared_ptr<Statement>& s, int depth) {
    if (!s) return {};
    Range r = rangeOfRaw(s, depth);
    auto& facts = state().facts;
    if (facts.empty()) return r;
    const std::string key = s->toString();
    bool hasLo = false, hasHi = false;
    int64_t lo = 0, hi = 0;
    for (const Fact& f : facts) {
        if (f.key != key) continue;
        if (f.hasLo) { lo = hasLo ? std::max(lo, f.lo) : f.lo; hasLo = true; }
        if (f.hasHi) { hi = hasHi ? std::min(hi, f.hi) : f.hi; hasHi = true; }
    }
    if (!hasLo && !hasHi) return r;
    if (r.known) {
        if (hasLo) r.lo = std::max(r.lo, lo);
        if (hasHi) r.hi = std::min(r.hi, hi);
        if (r.lo > r.hi) return r;   // contradictory guard: the body cannot run; leave it be
        return r;
    }
    if (hasLo && hasHi && lo <= hi) return span(lo, hi);
    return {};
}

// ---- recording ----

// `let name = value` (or a parameter-free declaration) inside a counted loop.
inline void declare(const std::string& name, const std::shared_ptr<Statement>& value) {
    if (!active() || name.empty()) return;
    Range r = rangeOf(value);
    state().entries.push_back({name, r, currentFrame(), {}});
}

// `name = ...`, `name += ...`, `name++`: the value is no longer known anywhere it was recorded.
inline bool mentions(const std::string& key, const std::string& name) {
    const std::string needle = "GetVariable:" + name;
    for (size_t at = key.find(needle); at != std::string::npos; at = key.find(needle, at + 1)) {
        const size_t end = at + needle.size();
        if (end >= key.size() || !(std::isalnum(static_cast<unsigned char>(key[end])) || key[end] == '_')) return true;
    }
    return false;
}

inline void reassign(const std::string& name) {
    for (auto& e : state().entries)
        if (e.name == name) e.range = {};
    for (auto& f : state().floors)
        if (f.name == name) f.name.clear();   // cleared in place: the loop frames remember positions
    // Cleared in place, not erased: the frames above remember positions in this vector.
    for (auto& f : state().facts)
        if (mentions(f.key, name)) f.key.clear();
}

// The facts an `if` condition gives its body: comparisons against a value of known range, joined by `&&`.
// `negate` collects what holds when the condition is false (after `if (cond) { return; }`):
// `a || b` false means neither holds, and each comparison flips (`!(i >= n)` is `i < n`).
inline void collectFacts(const std::shared_ptr<Statement>& cond, std::vector<Fact>& out, int depth = 0,
                         bool negate = false) {
    auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(cond);
    if (!bin || depth > 16) return;
    auto op = bin->getOperator().getType();
    if (op == (negate ? TokenTypes::LogicalOr : TokenTypes::LogicalAnd)) {
        collectFacts(bin->getLeft(), out, depth + 1, negate);
        collectFacts(bin->getRight(), out, depth + 1, negate);
        return;
    }
    if (negate) {
        switch (op) {
            case TokenTypes::LessThan:     op = TokenTypes::GreaterEqual; break;
            case TokenTypes::LessEqual:    op = TokenTypes::GreaterThan;  break;
            case TokenTypes::GreaterThan:  op = TokenTypes::LessEqual;    break;
            case TokenTypes::GreaterEqual: op = TokenTypes::LessThan;     break;
            default: return;
        }
    }
    if (op != TokenTypes::LessThan && op != TokenTypes::LessEqual &&
        op != TokenTypes::GreaterThan && op != TokenTypes::GreaterEqual) return;
    int64_t k = 0;
    // `E op R`: bound E by R's range.
    auto bound = [&](const std::shared_ptr<Statement>& e, const std::shared_ptr<Statement>& other, TokenTypes o) {
        if (!e || safeConstant(e, k)) return;
        const Range r = rangeOf(other);
        if (!detail::sane(r)) return;
        Fact f;
        f.key = e->toString();
        switch (o) {
            case TokenTypes::LessThan:     f.hasHi = true; f.hi = r.hi - 1; break;
            case TokenTypes::LessEqual:    f.hasHi = true; f.hi = r.hi;     break;
            case TokenTypes::GreaterThan:  f.hasLo = true; f.lo = r.lo + 1; break;
            case TokenTypes::GreaterEqual: f.hasLo = true; f.lo = r.lo;     break;
            default: return;
        }
        out.push_back(f);
    };
    auto flip = [](TokenTypes o) {
        switch (o) {
            case TokenTypes::LessThan:  return TokenTypes::GreaterThan;
            case TokenTypes::LessEqual: return TokenTypes::GreaterEqual;
            case TokenTypes::GreaterThan: return TokenTypes::LessThan;
            default: return TokenTypes::LessEqual;
        }
    };
    bound(bin->getLeft(), bin->getRight(), op);
    bound(bin->getRight(), bin->getLeft(), flip(op));   // `6 > i` reads as `i < 6`
}

// Facts learned from early exits (`if (i >= n) { return; }`) last until the end of the enclosing block.
class BlockFacts {
public:
    explicit BlockFacts(bool on) : on_(on) {
        if (!on_) return;
        mark_ = state().facts.size();
        state().blocks.push_back(state().nextBlock++);
    }
    ~BlockFacts() {
        if (!on_) return;
        if (state().facts.size() > mark_) state().facts.resize(mark_);
        if (!state().blocks.empty()) state().blocks.pop_back();
    }
    BlockFacts(const BlockFacts&) = delete;
    BlockFacts& operator=(const BlockFacts&) = delete;
private:
    bool on_ = false;
    size_t mark_ = 0;
};

inline size_t currentBlock() { return state().blocks.empty() ? 0 : state().blocks.back(); }

// Variables in `s` whose range is unknown; "?" stands for anything else unknown (a call, a field, ...).
inline void unknownVars(const std::shared_ptr<Statement>& s, std::vector<std::string>& out, int depth = 0) {
    if (!s || depth > 24) return;
    int64_t k = 0;
    if (safeConstant(s, k) || rangeOf(s).known) return;
    if (auto var = std::dynamic_pointer_cast<GetVariable>(s)) {
        if (std::find(out.begin(), out.end(), var->getName()) == out.end()) out.push_back(var->getName());
        return;
    }
    if (auto cast = std::dynamic_pointer_cast<ASTCast>(s)) return unknownVars(cast->getValue(), out, depth + 1);
    if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(s)) return unknownVars(un->getOperand(), out, depth + 1);
    if (auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(s)) {
        unknownVars(bin->getLeft(), out, depth + 1);
        unknownVars(bin->getRight(), out, depth + 1);
        return;
    }
    if (std::find(out.begin(), out.end(), "?") == out.end()) out.push_back("?");
}

// `index` as a * name + c, by evaluating it at name = 0, 1, 2 (everything else must be known exactly).
inline bool linearIn(const std::shared_ptr<Statement>& index, const std::string& name, int64_t& a, int64_t& c) {
    int64_t v[3];
    for (int x = 0; x < 3; ++x) {
        state().entries.push_back({name, exact(x), currentFrame(), {}});
        const Range r = rangeOf(index);
        state().entries.pop_back();
        if (!r.known || r.lo != r.hi) return false;
        v[x] = r.lo;
    }
    a = v[1] - v[0];
    c = v[0];
    return a != 0 && v[2] - v[1] == a;
}

// `index` as a * name + c where c is only known to lie in cLo..cHi (the other variables have ranges, as in
// `i - k * 4 + 3` with k in 1 to 8). Same evaluation at name = 0, 1, 2; both ends must move by the same step.
inline bool linearRanged(const std::shared_ptr<Statement>& index, const std::string& name, int64_t& a,
                         int64_t& cLo, int64_t& cHi) {
    Range v[3];
    for (int x = 0; x < 3; ++x) {
        state().entries.push_back({name, exact(x), currentFrame(), {}});
        v[x] = rangeOf(index);
        state().entries.pop_back();
        if (!detail::sane(v[x])) return false;
    }
    a = v[1].lo - v[0].lo;
    if (a == 0) return false;
    for (int x = 1; x < 3; ++x)
        if (v[x].lo - v[0].lo != a * x || v[x].hi - v[0].hi != a * x) return false;
    cLo = v[0].lo;
    cHi = v[0].hi;
    return true;
}

inline int64_t floorDiv(int64_t n, int64_t d) { int64_t q = n / d; return (n % d != 0 && ((n < 0) != (d < 0))) ? q - 1 : q; }
inline int64_t ceilDiv(int64_t n, int64_t d)  { return -floorDiv(-n, d); }

// Records `array[a * name + c]` (c anywhere in cLo..cHi; array of last index `last`) in the current block's
// group for `name`.
inline void noteUse(const std::string& file, const std::string& name, const FileSpan& at, const std::string& array,
                    int64_t a, int64_t cLo, int64_t cHi, int64_t last) {
    // 0 <= a*v + c <= last for every c in cLo..cHi
    int64_t lo, hi;
    if (a > 0) { lo = ceilDiv(-cLo, a);        hi = floorDiv(last - cHi, a); }
    else       { lo = ceilDiv(cHi - last, -a); hi = floorDiv(cLo, -a); }
    const size_t block = currentBlock();
    for (auto& g : state().groups) {
        if (g.block != block || g.file != file || g.name != name) continue;
        g.lo = std::max(g.lo, lo);
        g.hi = std::min(g.hi, hi);
        g.uses++;
        if (!array.empty()) g.arrays.insert(array);
        return;
    }
    Group g;
    g.block = block; g.file = file; g.name = name; g.first = at; g.uses = 1;
    g.hasLo = g.hasHi = true; g.lo = lo; g.hi = hi;
    if (!array.empty()) g.arrays.insert(array);
    state().groups.push_back(g);
}

// A counter that starts at a known value and only goes up never goes below it: a group's lower limit that the
// start already satisfies is dropped, so only the upper limit is reported.
inline void applyFloor(Group& g) {
    auto& f = state().floors;
    for (auto it = f.rbegin(); it != f.rend(); ++it) {
        if (it->name != g.name) continue;
        if (g.hasLo && g.lo <= it->start) g.hasLo = false;
        return;
    }
}

// `for (let i = 0; i < ab; ...)` with `EBITS[2 + i]` inside: `i` can't be bounded, but `ab` can. When only an
// upper limit is left on the counter and the loop's limit is linear in one unknown variable, the requirement
// moves to that variable (`ab` at most 94), which is what the caller or a guard can actually fix.
inline bool hoistToLimit(const Group& g, Group& out) {
    if (g.hasLo || !g.hasHi) return false;
    auto& f = state().floors;
    for (auto it = f.rbegin(); it != f.rend(); ++it) {
        if (it->name != g.name) continue;
        if (!it->limit) return false;
        std::vector<std::string> unknown;
        unknownVars(it->limit, unknown);
        int64_t a = 0, c = 0;
        if (unknown.size() != 1 || unknown[0] == "?" || !linearIn(it->limit, unknown[0], a, c)) return false;
        const int64_t H = it->inclusive ? g.hi : g.hi + 1;   // i < limit, so limit may be one past the largest i
        out = g;
        out.name = unknown[0];
        out.hasLo = out.hasHi = false;
        if (a > 0) { out.hasHi = true; out.hi = floorDiv(H - c, a); }
        else       { out.hasLo = true; out.lo = ceilDiv(c - H, -a); }
        return true;
    }
    return false;
}

// Takes the groups of the block that is ending (reported by IndexAccess's flushBoundsGroups).
inline std::vector<Group> takeGroups(size_t block) {
    std::vector<Group> out, keep;
    for (auto& g : state().groups) (g.block == block ? out : keep).push_back(g);
    state().groups.swap(keep);
    return out;
}

// Prints a group as the in-function warning (IndexAccessStatment.cpp).
void reportBoundsGroup(const Group& g);
// Settles every precondition against the recorded call sites; run once after the check, before the report.
void resolveCallerPreconditions();

// `name = ...` on a parameter: its value no longer comes from the caller.
inline void noteAssigned(const std::string& name) {
    if (!state().func.empty()) state().assigned.insert(name);
}

// A function used as a value (`&f`, a callback): anything can call it, so callers can't settle its bounds.
inline void noteEscape(const std::string& mangledName) {
    if (!mangledName.empty()) state().escaped.insert(mangledName);
}

// Called as a group is reported. True when the group bounds a parameter of a function whose callers are
// all visible: it becomes a precondition and the warning is left to the end.
inline bool deferToCallers(const Group& g) {
    auto& s = state();
    if (s.func.empty() || !s.callersVisible || (g.hasLo && g.hasHi && g.lo > g.hi)) return false;
    for (size_t i = 0; i < s.params.size(); ++i) {
        if (s.params[i] != g.name) continue;
        Precondition p;
        p.func = s.func; p.display = s.display; p.param = g.name; p.index = i; p.group = g;
        s.preconditions.push_back(std::move(p));
        return true;
    }
    return false;
}

// Records the arguments of a call to `func` (positional ones only: named arguments make the order unknown).
inline void noteCall(const std::string& func, const std::vector<std::shared_ptr<Statement>>& args, bool positional,
                     const FileSpan& at) {
    if (func.empty()) return;
    for (const auto& c : state().calls)
        if (c.func == func && c.at.start.line == at.start.line && c.at.start.col == at.start.col &&
            c.at.start.filePath == at.start.filePath) return;   // the same call expressed twice
    auto& s = state();
    CallSite c;
    c.func = func;
    c.at = at;
    c.inFunc = s.func; c.inDisplay = s.display; c.inVisible = s.callersVisible;
    for (const auto& a : args) {
        c.args.push_back(positional ? rangeOf(a) : Range{});
        ParamForm f;
        if (positional && c.inVisible && !c.args.back().known) {
            std::vector<std::string> unknown;
            unknownVars(a, unknown);
            int64_t k = 0, off = 0;
            if (unknown.size() == 1 && unknown[0] != "?" && linearIn(a, unknown[0], k, off)) {
                for (size_t i = 0; i < s.params.size(); ++i)
                    if (s.params[i] == unknown[0]) { f.ok = true; f.param = unknown[0]; f.index = i; f.a = k; f.c = off; break; }
            }
        }
        c.forms.push_back(f);
    }
    s.calls.push_back(std::move(c));
}

// Holds the function whose body is being checked. Parameters that stay unbounded are kept as preconditions
// while it is open; on close, those whose parameter was reassigned in the body go back to being warnings.
class FunctionScope {
public:
    FunctionScope(bool on, const std::string& func, const std::string& display, std::vector<std::string> params,
                  bool callersVisible) : on_(on) {
        if (!on_) return;
        auto& s = state();
        prev_ = {s.func, s.display, s.params, s.callersVisible, s.assigned};
        mark_ = s.preconditions.size();
        s.func = func; s.display = display; s.params = std::move(params);
        s.callersVisible = callersVisible;
        s.assigned.clear();
    }
    ~FunctionScope() {
        if (!on_) return;
        auto& s = state();
        for (const auto& name : s.assigned) s.reassigned.insert(s.func + "\x1f" + name);
        std::vector<Precondition> kept;
        for (size_t i = mark_; i < s.preconditions.size(); ++i) {
            if (s.assigned.count(s.preconditions[i].param)) reportBoundsGroup(s.preconditions[i].group);
            else kept.push_back(s.preconditions[i]);
        }
        s.preconditions.resize(mark_);
        for (auto& p : kept) s.preconditions.push_back(std::move(p));
        std::tie(s.func, s.display, s.params, s.callersVisible, s.assigned) = prev_;
    }
    FunctionScope(const FunctionScope&) = delete;
    FunctionScope& operator=(const FunctionScope&) = delete;
private:
    bool on_ = false;
    size_t mark_ = 0;
    std::tuple<std::string, std::string, std::vector<std::string>, bool, std::set<std::string>> prev_;
};

// After `if (cond) { ...; return; }` with no else, the rest of the block runs only when cond was false.
inline void assumeFalse(const std::shared_ptr<Statement>& cond) {
    std::vector<Fact> found;
    collectFacts(cond, found, 0, true);
    for (auto& f : found) state().facts.push_back(f);
}

// Holds an `if` condition's facts while its body is checked.
class Narrowing {
public:
    Narrowing(bool on, const std::shared_ptr<Statement>& cond) : on_(on) {
        if (!on_) return;
        mark_ = state().facts.size();
        std::vector<Fact> found;
        collectFacts(cond, found);
        for (auto& f : found) state().facts.push_back(f);
    }
    ~Narrowing() {
        if (on_ && state().facts.size() > mark_) state().facts.resize(mark_);
    }
    Narrowing(const Narrowing&) = delete;
    Narrowing& operator=(const Narrowing&) = delete;
private:
    bool on_ = false;
    size_t mark_ = 0;
};

// Analyses a for-loop header. Returns true (and fills name/range/limit) for a counted loop:
// the counter starts at a known range, the condition bounds it, and the step moves toward that bound.
inline bool countedLoop(const std::shared_ptr<Statement>& init, const std::shared_ptr<Statement>& cond,
                        const std::shared_ptr<Statement>& incr, std::string& name, Range& range, Limit& limit) {
    auto decl = std::dynamic_pointer_cast<AssignVariable>(init);
    if (!decl) return false;
    name = decl->getName();
    const Range start = rangeOf(decl->getValue());
    if (!detail::sane(start)) return false;

    // Step: +1 style (`i = i + c`, `i += c`, `i++`) or -1 style.
    int direction = 0;
    auto stepOf = [&](const std::shared_ptr<Statement>& v) {
        if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(v)) {
            auto g = std::dynamic_pointer_cast<GetVariable>(un->getOperand());
            if (!g || g->getName() != name) return;
            if (un->getOperator().getType() == TokenTypes::Increment) direction = 1;
            if (un->getOperator().getType() == TokenTypes::Decrement) direction = -1;
            return;
        }
        auto b = std::dynamic_pointer_cast<ASTBinaryExpression>(v);
        if (!b) return;
        auto g = std::dynamic_pointer_cast<GetVariable>(b->getLeft());
        int64_t c = 0;
        if (!g || g->getName() != name || !safeConstant(b->getRight(), c) || c == 0) return;
        if (b->getOperator().getType() == TokenTypes::Plus)  direction = c > 0 ? 1 : -1;
        if (b->getOperator().getType() == TokenTypes::Minus) direction = c > 0 ? -1 : 1;
    };
    if (auto step = std::dynamic_pointer_cast<AssignVariable>(incr)) {
        if (step->getName() != name) return false;
        stepOf(step->getValue());
    } else {
        stepOf(incr);
    }
    if (direction == 0) return false;

    // Condition: `i < E`, `i <= E` (counting up) or `i > E`, `i >= E` (counting down).
    auto c = std::dynamic_pointer_cast<ASTBinaryExpression>(cond);
    if (!c) return false;
    auto g = std::dynamic_pointer_cast<GetVariable>(c->getLeft());
    if (!g || g->getName() != name) return false;
    const auto op = c->getOperator().getType();
    const Range bound = rangeOf(c->getRight());
    if (!detail::sane(bound)) return false;

    int64_t k = 0;
    if (std::dynamic_pointer_cast<IntegerLiteral>(c->getRight()) && safeConstant(c->getRight(), k)) {
        limit.literal = true;
        limit.at = c->getRight()->getSpan();
        limit.value = k;
    }
    if (direction > 0 && (op == TokenTypes::LessThan || op == TokenTypes::LessEqual)) {
        limit.inclusive = op == TokenTypes::LessEqual;
        const int64_t hi = limit.inclusive ? bound.hi : bound.hi - 1;
        if (hi < start.lo) { range = start; return true; }   // body never runs; keep it quiet
        range = span(start.lo, hi);
        return true;
    }
    if (direction < 0 && (op == TokenTypes::GreaterThan || op == TokenTypes::GreaterEqual)) {
        const int64_t lo = op == TokenTypes::GreaterEqual ? bound.lo : bound.lo + 1;
        if (lo > start.hi) { range = start; return true; }
        range = span(lo, start.hi);
        limit.literal = false;   // the size fix only makes sense for an upper limit
        return true;
    }
    return false;
}

// A loop whose limit is unknown but that starts at a known value and only counts up (`for (let i = 32; i < lim; i = i + 4)`):
// the counter is never below its start.
inline bool risingFrom(const std::shared_ptr<Statement>& init, const std::shared_ptr<Statement>& incr,
                       std::string& name, int64_t& start) {   // (the limit is read separately by limitOf)
    auto decl = std::dynamic_pointer_cast<AssignVariable>(init);
    if (!decl) return false;
    name = decl->getName();
    const Range r = rangeOf(decl->getValue());
    if (!detail::sane(r)) return false;
    int direction = 0;
    auto stepOf = [&](const std::shared_ptr<Statement>& v) {
        if (auto un = std::dynamic_pointer_cast<ASTUnaryExpression>(v)) {
            auto g = std::dynamic_pointer_cast<GetVariable>(un->getOperand());
            if (g && g->getName() == name && un->getOperator().getType() == TokenTypes::Increment) direction = 1;
            return;
        }
        auto b = std::dynamic_pointer_cast<ASTBinaryExpression>(v);
        if (!b) return;
        auto g = std::dynamic_pointer_cast<GetVariable>(b->getLeft());
        int64_t c = 0;
        if (!g || g->getName() != name || !safeConstant(b->getRight(), c) || c == 0) return;
        if (b->getOperator().getType() == TokenTypes::Plus && c > 0) direction = 1;
        if (b->getOperator().getType() == TokenTypes::Minus && c < 0) direction = 1;
    };
    if (auto step = std::dynamic_pointer_cast<AssignVariable>(incr)) {
        if (step->getName() != name) return false;
        stepOf(step->getValue());
    } else {
        stepOf(incr);
    }
    if (direction <= 0) return false;
    start = r.lo;
    return true;
}

// Opens a frame for the loop's body; the counter (when the loop is counted) lives in it.
// Closes on destruction, dropping everything recorded inside.
class LoopFrame {
public:
    LoopFrame(bool on, const std::shared_ptr<Statement>& init, const std::shared_ptr<Statement>& cond,
              const std::shared_ptr<Statement>& incr) : on_(on) {
        if (!on_) return;
        auto& s = state();
        mark_ = s.entries.size();
        floorMark_ = s.floors.size();
        s.frames.push_back(s.nextFrame++);
        std::string name;
        Range range;
        Limit limit;
        if (countedLoop(init, cond, incr, name, range, limit)) {
            s.entries.push_back({name, range, s.frames.back(), limit});
        } else {
            int64_t start = 0;
            if (risingFrom(init, incr, name, start)) {
                Floor f;
                f.name = name;
                f.start = start;
                if (auto c = std::dynamic_pointer_cast<ASTBinaryExpression>(cond)) {
                    auto g = std::dynamic_pointer_cast<GetVariable>(c->getLeft());
                    const auto op = c->getOperator().getType();
                    if (g && g->getName() == name && (op == TokenTypes::LessThan || op == TokenTypes::LessEqual)) {
                        f.limit = c->getRight();
                        f.inclusive = op == TokenTypes::LessEqual;
                    }
                }
                s.floors.push_back(std::move(f));
            }
        }
    }
    ~LoopFrame() {
        if (!on_) return;
        auto& s = state();
        if (s.entries.size() > mark_) s.entries.resize(mark_);
        if (s.floors.size() > floorMark_) s.floors.resize(floorMark_);
        if (!s.frames.empty()) s.frames.pop_back();
        if (s.frames.empty()) s.reported.clear();
    }
    LoopFrame(const LoopFrame&) = delete;
    LoopFrame& operator=(const LoopFrame&) = delete;
private:
    bool on_ = false;
    size_t mark_ = 0, floorMark_ = 0;
};

// True the first time `index` into an array of `size` is reported in the current loop: the same
// unproven `i` used on five arrays gives one warning, not five.
inline bool firstReport(const std::string& file, const std::string& index, uint64_t size) {
    if (!active()) return true;
    return state().reported.insert({file, currentFrame(), index, size}).second;
}

} // namespace SafeRanges
} // namespace Omniscript