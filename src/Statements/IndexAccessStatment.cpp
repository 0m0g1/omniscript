// IndexAccessStatment.cpp
#include <map>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/LiteralStatements.h>

#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/SafeConstant.h>
#include <omniscript/Safety/SafeRanges.h>
#include <omniscript/Diagnostics/FixSuggestions.h>
#include <cctype>
#include <omniscript/Types/DerivedTypes.h>

namespace Omniscript {

namespace {

// Line `line` (1-based) of `path`, without its line ending; "" when unreadable.
std::string sourceLine(const std::string& path, size_t line) {
    std::ifstream file(path);
    std::string text;
    for (size_t n = 0; n < line; ++n)
        if (!std::getline(file, text)) return "";
    if (!text.empty() && text.back() == '\r') text.pop_back();
    return text;
}

// Source text inside the `[...]` that contains column `col` (1-based) of `text`, with the 0-based
// offset of its `[` in `open`. The index's own span can start inside it (a binary expression's span
// starts at its operator), so walk back to the unmatched `[` first.
std::string indexText(const std::string& text, size_t col, size_t* open = nullptr, size_t* close = nullptr) {
    if (col == 0 || col > text.size()) return "";
    int depth = 0;
    size_t start = std::string::npos;
    for (size_t i = col - 1; i-- > 0;) {
        const char c = text[i];
        if (c == ')' || c == ']') ++depth;
        else if (c == '(') { if (depth == 0) continue; --depth; }   // `(` left open belongs to the index
        else if (c == '[') { if (depth == 0) { start = i; break; } --depth; }
    }
    if (start == std::string::npos) return "";
    depth = 0;
    for (size_t i = start + 1; i < text.size(); ++i) {
        const char c = text[i];
        if (c == '(' || c == '[') ++depth;
        else if (c == ')' || c == ']') {
            if (depth == 0) {
                if (c != ']') return "";
                std::string out = text.substr(start + 1, i - start - 1);
                const size_t f = out.find_first_not_of(" \t");
                if (f == std::string::npos) return "";
                out = out.substr(f);
                while (!out.empty() && std::isspace(static_cast<unsigned char>(out.back()))) out.pop_back();
                if (open) *open = start;
                if (close) *close = i;
                return out;
            }
            --depth;
        } else if (c == '"' || c == '\'' || c == '`' || c == ';') return "";
    }
    return "";
}

// The statement that starts at the access (0-based `from`), when it is the start of a statement
// (`a[i] = v;` alone on a line or right after `{` / `;`). Returns its end, one past the `;`, or npos.
size_t statementEnd(const std::string& line, size_t from) {
    size_t before = from;
    while (before > 0 && (line[before - 1] == ' ' || line[before - 1] == '\t')) --before;
    if (before > 0 && line[before - 1] != '{' && line[before - 1] != ';') return std::string::npos;
    int depth = 0;
    for (size_t i = from; i < line.size(); ++i) {
        const char c = line[i];
        if (c == '(' || c == '[' || c == '{') ++depth;
        else if (c == ')' || c == ']' || c == '}') { if (depth == 0) return std::string::npos; --depth; }
        else if (c == '"' || c == '\'' || c == '`') return std::string::npos;
        else if (c == '/' && i + 1 < line.size() && line[i + 1] == '/') return std::string::npos;
        else if (c == ';' && depth == 0) return i + 1;
    }
    return std::string::npos;
}

// The test that keeps `index` inside an array of `size`, e.g. `i < 6` or `(o + 1) >= 0 && (o + 1) < 6`.
std::string boundsTest(const std::string& index, bool needsLower, uint64_t size) {
    const bool simple = std::all_of(index.begin(), index.end(), [](char c) {
        return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '.';
    });
    const std::string idx = simple ? index : "(" + index + ")";
    return (needsLower ? idx + " >= 0 && " : std::string()) + idx + " < " + std::to_string(size);
}

// `a[i] = v;` -> an `if` around it. A statement alone on its line becomes
//     if (i < 6) {
//         a[i] = v;
//     }
// and one sharing a line (`{ a[i] = v; }`) stays on that line. Only for a statement that begins with
// the access, so declarations (`let x = a[i];`) are never wrapped: the braces would hide the name.
void addGuardFix(const FileSpan& at, const std::string& line, const std::string& index, bool needsLower,
                 uint64_t size) {
    if (index.empty() || at.start.col == 0 || at.start.col > line.size()) return;
    const size_t from = at.start.col - 1;
    const size_t end = statementEnd(line, from);
    if (end == std::string::npos) return;
    const std::string body = line.substr(from, end - from);
    const std::string test = boundsTest(index, needsLower, size);

    const size_t first = line.find_first_not_of(" \t");
    const bool ownLine = first == from && line.find_first_not_of(" \t", end) == std::string::npos;
    FixSuggestions::Fix fix;
    if (ownLine) {
        const std::string indent = line.substr(0, from);
        const std::string step = indent.find('\t') != std::string::npos ? "\t" : "    ";
        fix = {at.start.line, 0, line.size(), indent + "if (" + test + ") {\n" + indent + step + body + "\n" + indent + "}",
               line, "Only run this when " + test};
        fix.anchorLine = at.start.line;
        fix.anchorCol = at.start.col;
    } else {
        fix = {at.start.line, from, end, "if (" + test + ") { " + body + " }", body, "Only run this when " + test};
    }
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

// A read such as `let e = a[i];` -> `let e = (i < 6 ? a[i] : 0);`, for number arrays.
void addReadFix(const FileSpan& at, const std::string& line, const std::string& index, bool needsLower,
                uint64_t size, bool isFloat) {
    if (index.empty() || at.start.col == 0 || at.start.col > line.size()) return;
    const size_t from = at.start.col - 1;
    size_t open = line.find('[', from), close = std::string::npos;
    if (open == std::string::npos) return;
    if (indexText(line, open + 2, &open, &close) != index || close == std::string::npos) return;
    const std::string access = line.substr(from, close + 1 - from);
    const std::string test = boundsTest(index, needsLower, size);
    FixSuggestions::Fix fix{at.start.line, from, close + 1,
                            "(" + test + " ? " + access + " : " + (isFloat ? "0.0" : "0") + ")", access,
                            "Read " + std::string(isFloat ? "0.0" : "0") + " when the index is outside the array"};
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

// Power-of-two array (emulator memory, ring buffers): `a[x]` -> `a[(x) & (size - 1)]`, wrapping like a mirror.
void addWrapFix(const FileSpan& at, const std::string& line, uint64_t size) {
    if (size < 2 || (size & (size - 1)) != 0 || at.start.col == 0 || at.start.col > line.size()) return;
    size_t open = line.find('[', at.start.col - 1);
    if (open == std::string::npos) return;
    const std::string text = indexText(line, open + 2, &open);
    if (text.empty()) return;
    const size_t from = line.find(text, open + 1);
    if (from == std::string::npos) return;
    const std::string mask = std::to_string(size - 1);
    const bool simple = std::all_of(text.begin(), text.end(), [](char c) {
        return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '.';
    });
    FixSuggestions::Fix fix{at.start.line, from, from + text.size(),
                            (simple ? text : "(" + text + ")") + " & " + mask, text,
                            "Wrap the index into the array (& " + mask + ")"};
    fix.anchorLine = at.start.line;
    fix.anchorCol = at.start.col;
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

// The index is a loop counter whose literal limit lets it run past the array: offer the array's size.
void addLimitFix(const FileSpan& at, const SafeRanges::Entry& counter, uint64_t size) {
    const auto& lim = counter.limit;
    if (!lim.literal || !lim.at.hasPosition() || lim.at.start.filePath != at.start.filePath) return;
    const std::string line = sourceLine(lim.at.start.filePath, lim.at.start.line);
    const std::string old = std::to_string(lim.value);
    const size_t start = lim.at.start.col - 1;
    if (start + old.size() > line.size() || line.compare(start, old.size(), old) != 0) return;
    const std::string replacement = std::to_string(lim.inclusive ? size - 1 : size);
    FixSuggestions::Fix fix{lim.at.start.line, start, start + old.size(), replacement, old,
                            "Stop the loop at " + replacement + (lim.inclusive ? " (the last index)" : " (the array's size)")};
    fix.anchorLine = at.start.line;
    fix.anchorCol = at.start.col;
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

} // namespace

// --safety-check on `container[index]` where the container is a fixed-size array of `size` elements.
void IndexAccess::checkBounds(uint64_t size) {
    const FileSpan at = getSpan();
    // Writes and statements get an `if` around them; reads of numbers get `cond ? a[i] : 0`.
    auto addFixes = [&](const FileSpan& at, const std::string& line, const std::string& text, bool needsLower,
                        uint64_t size) {
        const size_t before = statementEnd(line, at.start.col ? at.start.col - 1 : 0);
        if (assignmentValue || before != std::string::npos) addGuardFix(at, line, text, needsLower, size);
        else if (auto t = getType(); t && (t->isInteger() || t->isFloat()))
            addReadFix(at, line, text, needsLower, size, t->isFloat());
        addWrapFix(at, line, size);
    };
    const bool strict = SafeRegions::contains(at);
    const std::string sizeText = std::to_string(size);
    const int64_t last = static_cast<int64_t>(size) - 1;

    int64_t k = 0;
    if (safeConstant(index, k)) {
        if (k < 0 || k > last)
            console.reportSafety(strict,
                "Index " + std::to_string(k) + " is out of bounds for an array of " + sizeText + " elements",
                "Use an index from 0 to " + std::to_string(last), at);
        return;
    }

    const SafeRanges::Range r = SafeRanges::rangeOf(index);
    if (r.known && r.lo >= 0 && r.hi <= last) return;   // proven inside: nothing to say

    const std::string line = sourceLine(at.start.filePath, at.start.line);
    const FileSpan isp = index->getSpan();
    std::string text = (isp.hasPosition() && isp.start.line == at.start.line) ? indexText(line, isp.start.col) : "";
    if (text.empty() && at.start.col > 0 && at.start.col <= line.size()) {   // no usable index span: first `[` after the access
        const size_t open = line.find('[', at.start.col - 1);
        if (open != std::string::npos) text = indexText(line, open + 2);
    }
    const std::string key = text.empty() ? index->toString() : text;
    const std::string shown = text.empty() ? "this index" : "`" + text + "`";

    if (r.known) {
        // The reachable values are known and some fall outside: say which.
        if (!SafeRanges::firstReport(at.start.filePath, key, size)) return;
        std::string reach = r.lo == r.hi ? std::to_string(r.lo)
                                         : std::to_string(r.lo) + " to " + std::to_string(r.hi);
        std::string help = r.hi > last ? "The largest valid index is " + std::to_string(last)
                                       : "Indexes start at 0";
        if (auto var = std::dynamic_pointer_cast<GetVariable>(index)) {
            if (const auto* counter = SafeRanges::find(var->getName()); counter && counter->limit.literal && r.hi > last) {
                addLimitFix(at, *counter, size);
                help += "; the loop's limit lets it go further";
            }
        }
        addFixes(at, line, text, r.lo < 0, size);
        console.reportSafety(strict,
            "Index " + shown + " can be " + reach + ", but the array has " + sizeText + " elements",
            help, at);
        return;
    }

    // Nothing is known about the index: this is a guess, so it can be turned off and is said once per loop.
    auto bin = std::dynamic_pointer_cast<ASTBinaryExpression>(index);
    const bool limited = bin && (bin->getOperator().getType() == TokenTypes::Modulo ||
                                 bin->getOperator().getType() == TokenTypes::BitwiseAnd);   // `i % n`, `i & mask`
    if (limited || !SafeRegions::boundsGuesses()) return;

    // One unknown variable used linearly (`GIO[8 + 2 * b]`): group every such use of it in this block
    // and report once, with the range of `b` that keeps them all inside (flushBoundsGroups).
    if (!strict && SafeRanges::currentBlock() != 0) {
        std::vector<std::string> unknown;
        SafeRanges::unknownVars(index, unknown);
        int64_t a = 0, cLo = 0, cHi = 0;
        if (unknown.size() == 1 && unknown[0] != "?" && SafeRanges::linearRanged(index, unknown[0], a, cLo, cHi)) {
            std::string array;
            if (at.start.col > 0 && at.start.col <= line.size()) {
                const size_t open = line.find('[', at.start.col - 1);
                if (open != std::string::npos) array = line.substr(at.start.col - 1, open - (at.start.col - 1));
            }
            SafeRanges::noteUse(at.start.filePath, unknown[0], at, array, a, cLo, cHi, last);
            return;
        }
    }
    if (!SafeRanges::firstReport(at.start.filePath, key, size)) return;
    addFixes(at, line, text, true, size);
    console.reportSafety(strict,
        "Index " + shown + " might be out of bounds: the array has " + sizeText + " elements",
        "Nothing bounds it here. Check it first: `if (" + (text.empty() ? std::string("i") : text) + " >= " + sizeText +
        ") { return; }`, or wrap the use in an `if`", at);
}

// Reports the grouped uses of a block that is ending: one warning per variable, at its first use, with a
// fix that returns early unless the variable is in the range every use needs.
void flushBoundsGroups(size_t block) {
    for (auto g : SafeRanges::takeGroups(block)) {
        SafeRanges::applyFloor(g);   // `for (let i = 32; ...)` never goes below 32
        if (SafeRanges::Group moved; SafeRanges::hoistToLimit(g, moved)) g = moved;   // `i < ab`: bound `ab` instead
        // A parameter of a function that is only called from places the check can see: the callers decide.
        if (SafeRanges::deferToCallers(g)) continue;
        SafeRanges::reportBoundsGroup(g);
    }
}

namespace SafeRanges {

namespace {

std::string wantText(bool hasLo, int64_t lo, bool hasHi, int64_t hi) {
    if (hasLo && hasHi) return std::to_string(lo) + " to " + std::to_string(hi);
    if (hasHi) return "at most " + std::to_string(hi);
    return "at least " + std::to_string(lo);
}

std::string guardText(const std::string& name, bool hasLo, int64_t lo, bool hasHi, int64_t hi) {
    std::string cond;
    if (hasLo) cond = name + " < " + std::to_string(lo);
    if (hasHi) cond += (cond.empty() ? "" : " || ") + name + " > " + std::to_string(hi);
    return "if (" + cond + ") { return; }";
}

std::string arraysText(const Group& g) {
    std::string arrays;
    for (const auto& name : g.arrays) arrays += (arrays.empty() ? "" : ", ") + name;
    return arrays.empty() ? "the array" : arrays;
}

void addGuardFixAt(const FileSpan& at, const std::string& guard, const std::string& why) {
    const std::string line = sourceLine(at.start.filePath, at.start.line);
    const size_t first = line.find_first_not_of(" \t");
    if (first == std::string::npos) return;
    FixSuggestions::Fix fix{at.start.line, 0, 0, line.substr(0, first) + guard + "\n", "", why};
    fix.anchorLine = at.start.line;
    fix.anchorCol = at.start.col;
    fix.automatic = false;
    FixSuggestions::add(at.start.filePath, fix);
}

} // namespace

// The in-function warning for one group, with a fix that returns early unless the variable is in range.
void reportBoundsGroup(const Group& g) {
    const FileSpan& at = g.first;
    const std::string arrays = arraysText(g);
    const std::string uses = g.uses == 1 ? "1 index into " + arrays
                                         : std::to_string(g.uses) + " indexes into " + arrays;
    if (g.hasLo && g.hasHi && g.lo > g.hi) {
        console.reportSafety(false,
            "No value of `" + g.name + "` keeps all " + uses + " in bounds",
            "Check the offsets: the uses need different ranges of `" + g.name + "`", at);
        return;
    }
    if (!g.hasLo && !g.hasHi) return;
    const std::string want = wantText(g.hasLo, g.lo, g.hasHi, g.hi);
    const std::string guard = guardText(g.name, g.hasLo, g.lo, g.hasHi, g.hi);
    addGuardFixAt(at, guard, "Return early unless " + g.name + " is " + want);
    console.reportSafety(false,
        "`" + g.name + "` is not bounded here, and " + uses + " need it to be " + want,
        "Bound it once before the first use: `" + guard + "`", at);
}

// A parameter that is only handed on to a function that needs it bounded, when nobody can vouch for it.
static void reportDerived(const Precondition& p) {
    const Group& g = p.group;
    const std::string want = wantText(g.hasLo, g.lo, g.hasHi, g.hi);
    const std::string guard = guardText(g.name, g.hasLo, g.lo, g.hasHi, g.hi);
    addGuardFixAt(g.first, guard, "Return early unless " + g.name + " is " + want);
    console.reportSafety(false,
        "`" + g.name + "` is not bounded here, and `" + p.via + "` needs it to be " + want + " to stay inside " + arraysText(g),
        "Bound it before the call: `" + guard + "`", g.first);
}

// Settles every precondition (kept by deferToCallers) against the recorded calls.
//   1. A call whose argument is only a parameter of its own function (`this.ioHalf(o + 2)` inside `ioAddr(o)`) hands
//      the requirement up: that function now needs `o` in the range that keeps the argument in range. This repeats
//      until nothing changes.
//   2. A requirement that no call can vouch for (no call seen, address taken) is reported where it arises.
//   3. Otherwise each call that is out of range, or not known to be in range, gets the warning.
void resolveCallerPreconditions() {
    auto& s = state();
    using Key = std::pair<std::string, std::string>;
    std::map<Key, Precondition> pre;
    std::vector<Key> order;

    // Merges a requirement into the one already held for the same parameter. True when it tightened.
    auto merge = [&](const Precondition& p, bool addUses) {
        const Key k{p.func, p.param};
        auto it = pre.find(k);
        if (it == pre.end()) { pre.emplace(k, p); order.push_back(k); return true; }
        Group& e = it->second.group;
        const Group& g = p.group;
        bool changed = false;
        if (g.hasLo && (!e.hasLo || g.lo > e.lo)) { e.hasLo = true; e.lo = g.lo; changed = true; }
        if (g.hasHi && (!e.hasHi || g.hi < e.hi)) { e.hasHi = true; e.hi = g.hi; changed = true; }
        if (addUses) e.uses += g.uses;
        e.arrays.insert(g.arrays.begin(), g.arrays.end());
        if (!p.derived) it->second.derived = false;
        return changed;
    };
    for (const auto& p : s.preconditions) merge(p, true);

    auto eligible = [&](const std::string& func, const std::string& param) {
        return !func.empty() && !s.escaped.count(func) && !s.reassigned.count(func + "\x1f" + param);
    };
    auto proves = [](const Range& r, const Group& g) {
        return r.known && (!g.hasLo || r.lo >= g.lo) && (!g.hasHi || r.hi <= g.hi);
    };
    auto sitesOf = [&](const std::string& func) {
        std::vector<const CallSite*> out;
        for (const auto& c : s.calls) if (c.func == func) out.push_back(&c);
        return out;
    };
    auto argRange = [](const CallSite& c, size_t i) { return i < c.args.size() ? c.args[i] : Range{}; };
    auto formOf = [](const CallSite& c, size_t i) { return i < c.forms.size() ? c.forms[i] : ParamForm{}; };

    // 1. Pass requirements up.
    bool changed = true;
    int rounds = 0;
    while (changed && rounds++ < 64) {
        changed = false;
        for (size_t i = 0; i < order.size(); ++i) {
            const Precondition P = pre[order[i]];
            if (s.escaped.count(P.func)) continue;
            for (const CallSite* c : sitesOf(P.func)) {
                if (proves(argRange(*c, P.index), P.group)) continue;
                const ParamForm f = formOf(*c, P.index);
                if (!f.ok || !c->inVisible || !eligible(c->inFunc, f.param)) continue;
                // a * v + cc must stay inside P's range
                Precondition D;
                D.func = c->inFunc; D.display = c->inDisplay; D.param = f.param; D.index = f.index;
                D.derived = true; D.via = P.display;
                Group& g = D.group;
                g.name = f.param; g.first = c->at; g.file = c->at.start.filePath; g.uses = P.group.uses;
                g.arrays = P.group.arrays;
                if (f.a > 0) {
                    if (P.group.hasLo) { g.hasLo = true; g.lo = ceilDiv(P.group.lo - f.c, f.a); }
                    if (P.group.hasHi) { g.hasHi = true; g.hi = floorDiv(P.group.hi - f.c, f.a); }
                } else {
                    if (P.group.hasHi) { g.hasLo = true; g.lo = ceilDiv(f.c - P.group.hi, -f.a); }
                    if (P.group.hasLo) { g.hasHi = true; g.hi = floorDiv(f.c - P.group.lo, -f.a); }
                }
                if (merge(D, false)) changed = true;
            }
        }
    }
    if (changed) {   // not settling (recursion that keeps tightening): stop trusting the callers
        for (const auto& k : order) {
            const Precondition& p = pre[k];
            if (p.derived) reportDerived(p); else reportBoundsGroup(p.group);
        }
        s.preconditions.clear(); s.calls.clear(); s.escaped.clear(); s.reassigned.clear();
        return;
    }

    // 2 and 3. Report.
    for (const auto& k : order) {
        const Precondition& p = pre[k];
        const Group& g = p.group;
        const auto sites = sitesOf(p.func);
        if (sites.empty() || s.escaped.count(p.func)) {
            if (p.derived) reportDerived(p); else reportBoundsGroup(g);
            continue;
        }
        const std::string want = wantText(g.hasLo, g.lo, g.hasHi, g.hi);
        const std::string guard = guardText(g.name, g.hasLo, g.lo, g.hasHi, g.hi);
        const std::string arrays = arraysText(g);
        for (const CallSite* c : sites) {
            const Range r = argRange(*c, p.index);
            if (proves(r, g)) continue;
            const ParamForm f = formOf(*c, p.index);
            if (f.ok && c->inVisible && eligible(c->inFunc, f.param)) continue;   // handed up to that function's callers
            std::string message, help;
            if (r.known) {
                const std::string reach = r.lo == r.hi ? std::to_string(r.lo)
                                                       : std::to_string(r.lo) + " to " + std::to_string(r.hi);
                message = "This call can pass `" + p.param + "` = " + reach + " to `" + p.display + "`, which needs " +
                          want + " to stay inside " + arrays;
                help = "Keep the value within " + want + ", or bound `" + p.param + "` inside `" + p.display + "`: `" + guard + "`";
            } else {
                message = "`" + p.display + "` needs `" + p.param + "` to be " + want + " to stay inside " + arrays +
                          ", and nothing bounds it at this call";
                help = "Bound the value before the call, or inside `" + p.display + "`: `" + guard + "`";
            }
            console.reportSafety(false, message, help, c->at);
        }
    }
    s.preconditions.clear();
    s.calls.clear();
    s.escaped.clear();
    s.reassigned.clear();
}

} // namespace SafeRanges

IndexAccess::IndexAccess(std::shared_ptr<Statement> expr, std::shared_ptr<Statement> index) 
    : index(index) {
    this->expr = expr;
}

// Public methods
std::shared_ptr<Statement> IndexAccess::clone() const {
    auto cloned = std::make_shared<IndexAccess>(expr->clone(), index->clone());
    cloned->assignmentValue = assignmentValue ? assignmentValue->clone() : nullptr;
    
    cloned->arguments.reserve(arguments.size());
    for (const auto& arg : arguments) {
        cloned->arguments.push_back(arg->clone());
    }
    cloned->isCall = isCall;
    cloned->setSpan(getSpan());
    return cloned;
}

std::shared_ptr<Expression> IndexAccess::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    
    // Resolve container expression (handles chaining)
    auto containerExpr = resolveContainerExpression(scope);
    if (!containerExpr) {
        return nullptr;
    }
    
    // Operator overloading: `a[i]` on a user type that defines `can []` calls a.operator[](i); `a[i] = v` calls
    // a.operator[]=(i, v). Arrays, pointers and everything else keep the builtin behaviour below.
    if (!isCall) {
        auto containerType = containerExpr->getType();
        if (assignmentValue) {
            if (hasOperatorMethod(scope, containerType, "[]=")) {
                auto access = std::make_shared<MemberAccess>(expr, "operator[]=");
                access->setArguments({ index, assignmentValue });
                access->setSpan(getSpan());
                return access->express(scope);
            }
            if (hasOperatorMethod(scope, containerType, "[]")) {
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Type '%s' defines operator[] but not operator[]=, so its elements cannot be assigned",
                                     containerType->toString().c_str()),
                    "Add `can []= (index: ..., value: ...) => bool { ... }` to the type.",
                    getSpan()
                );
                return nullptr;
            }
        } else if (hasOperatorMethod(scope, containerType, "[]")) {
            auto access = std::make_shared<MemberAccess>(expr, "operator[]");
            access->setArguments({ index });
            access->setSpan(getSpan());
            return access->express(scope);
        }
    }

    // Resolve index expression
    auto indexExprValue = resolveIndexExpression(scope);
    if (!indexExprValue) {
        return nullptr;
    }
    
    // Validate container type and get element type
    auto elementType = validateAndGetElementType(containerExpr->getType());
    if (!elementType) {
        return nullptr;
    }
    
    setType(elementType);
    
    // `safe`: a constant index outside a fixed-size array is an error (reads and writes alike).
    if (SafeRegions::contains(getSpan())) {
        auto containerType = containerExpr->getType();
        int64_t k = 0;
        if (containerType && containerType->isFixedArray() && safeConstant(index, k)) {
            auto fixed = std::dynamic_pointer_cast<FixedArrayType>(containerType);
            if (fixed && fixed->size > 0 && (k < 0 || static_cast<uint64_t>(k) >= fixed->size)) {
                auto sp = index->getSpan();
                console.reportError(
                    Console::TYPE_ERROR,
                    "Constant index " + std::to_string(k) + " is out of bounds for an array of " +
                        std::to_string(fixed->size) + " elements",
                    "To resolve this:\n1. Use an index between 0 and " + std::to_string(fixed->size - 1),
                    sp.hasPosition() ? sp : getSpan()
                );
                return nullptr;
            }
        }
    }
    
    // --safety-check: indexes into a fixed-size array that are, or might be, outside it.
    if (SafeRegions::linting(getSpan())) {
        auto fixed = std::dynamic_pointer_cast<FixedArrayType>(containerExpr->getType());
        if (fixed && fixed->size > 0) checkBounds(fixed->size);
    }
    
    // Handle assignment if present
    auto assignmentExpr = processAssignment(scope);
    if (assignmentValue && !assignmentExpr) {
        return nullptr;
    }
    
    // Create the index access expression
    auto result = std::make_shared<IndexAccessExpression>(
        containerExpr, indexExprValue, type, assignmentExpr
    );
    
    result->type = type;
    result->setSpan(this->getSpan());
    return result;
}

std::string IndexAccess::toString() const {
    std::string base = "(" + (expr ? expr->toString() : "null") + 
                      "[" + (index ? index->toString() : "null") + "])";
    
    if (isSetter()) {
        return base + " = " + (assignmentValue ? assignmentValue->toString() : "null");
    } else if (isCall) {
        std::string argsStr = "(";
        for (size_t i = 0; i < arguments.size(); ++i) {
            argsStr += arguments[i] ? arguments[i]->toString() : "null";
            if (i + 1 < arguments.size()) argsStr += ", ";
        }
        argsStr += ")";
        return "Call: " + base + argsStr;
    } else {
        return "Get: " + base;
    }
}

std::string IndexAccess::formatError(const std::string& msg) const {
    return "Error in '" + toString() + "'.\n" + msg;
}

// Private helper method implementations
std::shared_ptr<Expression> IndexAccess::resolveContainerExpression(SymbolTableType scope) {
    // Handle chained index access (e.g., arr[0][1][2])
    if (auto indexAcc = std::dynamic_pointer_cast<IndexAccess>(expr)) {
        DEBUG_LOG("Resolving chained index access: " + indexAcc->toString());
        auto baseExpr = indexAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve chained index access:\n"
                                   "1. Check each index in the chain is valid\n"
                                   "2. Verify intermediate arrays are initialized\n"
                                   "3. Add debug output for each access step";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate chained index access base expression",
                suggestion,
                indexAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // Handle member access as container (e.g., obj.array[index])
    if (auto memberAcc = std::dynamic_pointer_cast<MemberAccess>(expr)) {
        DEBUG_LOG("Resolving member access as container: " + memberAcc->toString());
        auto baseExpr = memberAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve member access:\n"
                                   "1. Verify the base object exists\n"
                                   "2. Check member accessibility\n"
                                   "3. Ensure proper initialization";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate member access container expression",
                suggestion,
                memberAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // Handle arrow access as container (e.g., ptr->array[index])
    if (auto arrowAcc = std::dynamic_pointer_cast<ArrowAccess>(expr)) {
        DEBUG_LOG("Resolving arrow access as container: " + arrowAcc->toString());
        auto baseExpr = arrowAcc->express(scope);
        if (!baseExpr) {
            std::string suggestion = "To resolve arrow access:\n"
                                   "1. Verify the pointer is initialized\n"
                                   "2. Check pointer type compatibility\n"
                                   "3. Add debug output before access";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate arrow access container expression",
                suggestion,
                arrowAcc->getSpan()
            );
            return nullptr;
        }
        return baseExpr;
    }
    
    // General case - evaluate the container expression
    auto containerExpr = expr->express(scope);
    if (!containerExpr) {
        std::string suggestion = "To resolve container expression:\n"
                               "1. Check variable is declared\n"
                               "2. Verify proper initialization\n"
                               "3. Add debug output before access";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate container expression for index access",
            suggestion,
            expr->getSpan()
        );
        return nullptr;
    }
    
    DEBUG_LOG("Resolved container expression: " + containerExpr->getType()->toString());
    return containerExpr;
}

std::shared_ptr<Expression> IndexAccess::resolveIndexExpression(SymbolTableType scope) {
    // Handle complex index expressions (e.g., arr[obj.index], arr[func()])
    if (auto memberAcc = std::dynamic_pointer_cast<MemberAccess>(index)) {
        DEBUG_LOG("Resolving member access as index: " + memberAcc->toString());
        auto indexExpr = memberAcc->express(scope);
        if (!indexExpr) {
            std::string suggestion = "To resolve member access index:\n"
                                   "1. Verify the base object exists\n"
                                   "2. Check member accessibility\n"
                                   "3. Ensure proper initialization";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate member access index expression",
                suggestion,
                memberAcc->getSpan()
            );
            return nullptr;
        }
        return indexExpr;
    }
    
    if (auto arrowAcc = std::dynamic_pointer_cast<ArrowAccess>(index)) {
        DEBUG_LOG("Resolving arrow access as index: " + arrowAcc->toString());
        auto indexExpr = arrowAcc->express(scope);
        if (!indexExpr) {
            std::string suggestion = "To resolve arrow access index:\n"
                                   "1. Verify the pointer is initialized\n"
                                   "2. Check pointer type compatibility\n"
                                   "3. Add debug output before access";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Failed to evaluate arrow access index expression",
                suggestion,
                arrowAcc->getSpan()
            );
            return nullptr;
        }
        return indexExpr;
    }
    
    // General case - evaluate the index expression
    auto indexExprValue = index->express(scope);
    if (!indexExprValue) {
        std::string suggestion = "To resolve index expression:\n"
                               "1. Check index expression is valid\n"
                               "2. Verify proper initialization\n"
                               "3. Add debug output for index value";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate index expression",
            suggestion,
            index->getSpan()
        );
        return nullptr;
    }
    
    // Validate that index is numeric type
    auto indexType = indexExprValue->getType();
    if (!indexType->isInteger() && !indexType->isFloat()) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Use a numeric type for indexing\n"
            "2. Available conversions:\n"
            " - Explicit cast: `(%s)value`\n"
            " - Ensure index is an integer or float\n"
            "3. Verify index expression type",
            indexType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Index must be a numeric type, got: '%s'",
                             indexType->toString().c_str()),
            suggestion,
            index->getSpan()
        );
        return nullptr;
    }
    
    DEBUG_LOG("Resolved index expression: " + indexType->toString());
    return indexExprValue;
}

std::shared_ptr<Type> IndexAccess::validateAndGetElementType(
    std::shared_ptr<Type> containerType) {
    
    if (containerType->isArray()) {
        // The element type lives on ArrayType; the base Type::elementType field is never set for arrays.
        auto elementType = containerType->getElementType();
        if (!elementType) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure array type is properly defined\n"
                                   "2. Check array declaration for element type\n"
                                   "3. Verify type imports";
            console.reportError(
                Console::TYPE_ERROR,
                "Array type missing element type information",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        DEBUG_LOG("Array element type: " + elementType->toString());
        return elementType;
    }
    
    if (containerType->isPointer()) {
        // One level only: void** -> void*, P* -> P. (getBasePointeeType strips ALL levels.)
        auto pointeeType = containerType->getPointeeType();
        if (!pointeeType) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure pointer type is properly defined\n"
                                   "2. Check pointer declaration for pointee type\n"
                                   "3. Verify type imports";
            console.reportError(
                Console::TYPE_ERROR,
                "Pointer type missing pointee type information",
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        DEBUG_LOG("Pointer pointee type: " + pointeeType->toString());
        return pointeeType;
    }
    
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Declare as array or pointer: `%s`\n"
        "2. Check container type declaration\n"
        "3. Verify type compatibility",
        containerType->toString().c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("Index access requires an array or pointer type, got: '%s'",
                         containerType->toString().c_str()),
        suggestion,
        getSpan()
    );
    return nullptr;
}

std::shared_ptr<Expression> IndexAccess::processAssignment(SymbolTableType scope) {
    if (!assignmentValue) {
        return nullptr;
    }
    
    extendContextOf(assignmentValue);
    
    if (auto constructor = std::dynamic_pointer_cast<ObjectConstructorStatement>(assignmentValue)) {
        constructor->setInstanceName(getName());
    }
    
    // Give an untyped numeric literal the element type BEFORE expressing it, as `let x: u8 = 300;` does.
    // Otherwise `arr[1] = 300;` on a u8[] is expressed as an Int32 and wraps to 44 without the "does not fit" warning.
    if (type && (type->isInteger() || type->isFloat())) {
        if (auto lit = std::dynamic_pointer_cast<Literal>(assignmentValue)) {
            if (auto typedValue = std::dynamic_pointer_cast<TypedStatement>(assignmentValue)) {
                if (!typedValue->getType() || typedValue->getType()->isInvalid()) {
                    typedValue->setType(type);
                    typedValue->setRootType(type);
                }
            }
            (void)lit;
        }
    }

    auto assignmentExpr = assignmentValue->express(scope);
    if (!assignmentExpr) {
        std::string suggestion = "To resolve assignment:\n"
                               "1. Check right-hand expression validity\n"
                               "2. Verify type compatibility\n"
                               "3. Add debug output for the value";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Failed to evaluate assignment expression",
            suggestion,
            assignmentValue->getSpan()
        );
        return nullptr;
    }
    
    // Validate assignment type compatibility
    if (type && assignmentExpr->getType()) {
        // Numeric literals/values convert implicitly to numeric element types
        // (e.g. `vertices[0] = -1.0;` where vertices is float[] and -1.0 is Double).
        auto srcType = assignmentExpr->getType();
        const bool bothNumeric =
            (srcType->isInteger() || srcType->isFloat()) &&
            (type->isInteger() || type->isFloat());
        if (!bothNumeric && !Type::isSameOrCastableTo(srcType, type)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits",
                type->toString().c_str(),
                type->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Cannot assign '%s' to '%s'",
                                 assignmentExpr->getType()->toString().c_str(),
                                 type->toString().c_str()),
                suggestion,
                assignmentValue->getSpan()
            );
            return nullptr;
        }
    }
    
    DEBUG_LOG("Processed assignment: " + assignmentExpr->toString());
    return assignmentExpr;
}

} // namespace Omniscript