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
#include <omniscript/SafeConstant.h>
#include <algorithm>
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

struct State {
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

inline Range rangeOf(const std::shared_ptr<Statement>& s, int depth = 0) {
    using detail::sane;
    if (!s || depth > 24) return {};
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

// ---- recording ----

// `let name = value` (or a parameter-free declaration) inside a counted loop.
inline void declare(const std::string& name, const std::shared_ptr<Statement>& value) {
    if (!active() || name.empty()) return;
    Range r = rangeOf(value);
    state().entries.push_back({name, r, currentFrame(), {}});
}

// `name = ...`, `name += ...`, `name++`: the value is no longer known anywhere it was recorded.
inline void reassign(const std::string& name) {
    for (auto& e : state().entries)
        if (e.name == name) e.range = {};
}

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

// Opens a frame for the loop's body; the counter (when the loop is counted) lives in it.
// Closes on destruction, dropping everything recorded inside.
class LoopFrame {
public:
    LoopFrame(bool on, const std::shared_ptr<Statement>& init, const std::shared_ptr<Statement>& cond,
              const std::shared_ptr<Statement>& incr) : on_(on) {
        if (!on_) return;
        auto& s = state();
        mark_ = s.entries.size();
        s.frames.push_back(s.nextFrame++);
        std::string name;
        Range range;
        Limit limit;
        if (countedLoop(init, cond, incr, name, range, limit))
            s.entries.push_back({name, range, s.frames.back(), limit});
    }
    ~LoopFrame() {
        if (!on_) return;
        auto& s = state();
        if (s.entries.size() > mark_) s.entries.resize(mark_);
        if (!s.frames.empty()) s.frames.pop_back();
        if (s.frames.empty()) s.reported.clear();
    }
    LoopFrame(const LoopFrame&) = delete;
    LoopFrame& operator=(const LoopFrame&) = delete;
private:
    bool on_ = false;
    size_t mark_ = 0;
};

// True the first time `index` into an array of `size` is reported in the current loop: the same
// unproven `i` used on five arrays gives one warning, not five.
inline bool firstReport(const std::string& file, const std::string& index, uint64_t size) {
    if (!active()) return true;
    return state().reported.insert({file, currentFrame(), index, size}).second;
}

} // namespace SafeRanges
} // namespace Omniscript