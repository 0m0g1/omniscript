#pragma once
// Builds "write this instead" text for diagnostics, using the user's own source.
#include <cctype>
#include <algorithm>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
#include <vector>

namespace Omniscript::FixSuggestions {

// `line` holds `"text" + value` or `value + "text"` starting at byte `start`.
// Returns the equivalent template string, or "" when it cannot be rewritten safely.
inline std::string templateFromConcat(const std::string& line, size_t start, size_t* endOut = nullptr) {
    size_t i = start;
    auto skipSpaces = [&] { while (i < line.size() && (line[i] == ' ' || line[i] == '\t')) ++i; };

    auto readLiteral = [&](std::string& out) {
        if (i >= line.size() || line[i] != '"') return false;
        for (++i; i < line.size(); ++i) {
            if (line[i] == '"') { ++i; return true; }
            if (line[i] == '\\' && i + 1 < line.size()) {
                if (line[i + 1] != '"') out += line[i];
                ++i;
            }
            out += line[i];
        }
        return false;   // the literal does not end on this line
    };

    // One operand: runs up to a top-level `+ - , ; < > = ! & | ? :` or an unmatched bracket.
    auto readValue = [&](std::string& out) {
        const size_t begin = i;
        int depth = 0;
        for (; i < line.size(); ++i) {
            const char c = line[i];
            if (c == '"' || c == '\'' || c == '`') return false;
            if (c == '(' || c == '[') ++depth;
            else if (c == ')' || c == ']') { if (depth == 0) break; --depth; }
            else if (c == '-' && i + 1 < line.size() && line[i + 1] == '>') ++i;
            else if (depth == 0 && std::string("+-,;<>=!&|?:{}").find(c) != std::string::npos) break;
            else if (c == '/' && i + 1 < line.size() && line[i + 1] == '/') break;
        }
        size_t end = i;
        while (end > begin && std::isspace(static_cast<unsigned char>(line[end - 1]))) --end;
        out = line.substr(begin, end - begin);
        return depth == 0 && !out.empty();
    };

    std::string text, value;
    skipSpaces();
    const bool textFirst = i < line.size() && line[i] == '"';
    if (!(textFirst ? readLiteral(text) : readValue(value))) return "";
    skipSpaces();
    if (i >= line.size() || line[i] != '+') return "";
    ++i;
    skipSpaces();
    if (!(textFirst ? readValue(value) : readLiteral(text))) return "";
    if (text.find('`') != std::string::npos || text.find("${") != std::string::npos) return "";

    if (endOut) {   // one past the last rewritten byte
        while (i > start && (line[i - 1] == ' ' || line[i - 1] == '\t')) --i;
        *endOut = i;
    }

    // "the answer was" + ans  reads better as  `the answer was ${ans}`
    auto isWord = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == ':'; };
    const std::string slot = "${" + value + "}";
    if (textFirst) {
        if (!text.empty() && isWord(text.back())) text += ' ';
        return "`" + text + slot + "`";
    }
    if (!text.empty() && std::isalnum(static_cast<unsigned char>(text.front()))) text.insert(0, " ");
    return "`" + slot + text + "`";
}

// ---- Quick fixes (--fix) ----
// A diagnostic that knows the replacement calls add(); applyAll() rewrites the files afterwards.
// Offsets are 0-based bytes within one line, `end` exclusive, `line` 1-based.
struct Fix {
    size_t line, start, end;
    std::string replacement;
    std::string old;     // source text in the range; a fix is skipped if the file differs
    std::string title;   // shown by editors
    // The diagnostic this fix belongs to (1-based line and column). 0 = the diagnostic starts where the
    // edit does. Lets a warning on one line offer an edit on another (e.g. a loop's limit).
    size_t anchorLine = 0, anchorCol = 0;
    // false = offered in the editor only; --fix leaves it alone (it changes what the program does).
    bool automatic = true;

    size_t diagLine() const { return anchorLine ? anchorLine : line; }
    size_t diagCol() const  { return anchorLine ? anchorCol : start + 1; }
};

inline bool& enabled() {
    static bool on = false;
    return on;
}

inline std::map<std::string, std::vector<Fix>>& pending() {
    static std::map<std::string, std::vector<Fix>> fixes;
    return fixes;
}

inline void add(const std::string& path, const Fix& fix) {
    auto& fixes = pending()[path];
    for (const Fix& f : fixes)   // a node can be checked more than once
        if (f.line == fix.line && f.start == fix.start && f.end == fix.end && f.replacement == fix.replacement &&
            f.diagLine() == fix.diagLine() && f.diagCol() == fix.diagCol()) return;
    fixes.push_back(fix);
}

// The `,"fixes":[...]` member of a --diag-json object for the diagnostic starting at `line`:`column`
// (1-based), or "" when there is no safe rewrite. `quote` turns text into a quoted JSON string.
template <typename Quote>
std::string fixesJson(const std::string& path, size_t line, size_t column, Quote quote) {
    const auto found = pending().find(path);
    if (found == pending().end()) return "";
    std::string out;
    for (const Fix& f : found->second) {
        if (f.diagLine() != line || f.diagCol() != column) continue;
        if (!out.empty()) out += ",";
        out += "{\"title\":" + quote(f.title) + ",\"isPreferred\":" + (f.automatic ? "true" : "false") +
               ",\"edits\":[{\"file\":" + quote(path) +
               ",\"line\":" + std::to_string(f.line) + ",\"col\":" + std::to_string(f.start + 1) +
               ",\"endLine\":" + std::to_string(f.line) + ",\"endCol\":" + std::to_string(f.end + 1) +
               ",\"old\":" + quote(f.old) + ",\"text\":" + quote(f.replacement) + "}]}";
    }
    return out.empty() ? "" : ",\"fixes\":[" + out + "]";
}

// Applies the recorded fixes and returns how many were written. Line endings are left as they are.
inline size_t applyAll() {
    size_t applied = 0;
    for (auto& [path, fixes] : pending()) {
        std::ifstream in(path, std::ios::binary);
        if (!in) continue;
        std::string source((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
        in.close();

        // Last position first, so earlier offsets stay valid.
        std::sort(fixes.begin(), fixes.end(), [](const Fix& a, const Fix& b) {
            return a.line != b.line ? a.line > b.line : a.start > b.start;
        });
        size_t count = 0, lastLine = 0, lastStart = 0;
        for (const Fix& f : fixes) {
            if (!f.automatic) continue;                               // editor-only fix
            if (f.line == lastLine && f.end > lastStart) continue;   // duplicate or overlapping
            size_t at = 0;
            for (size_t n = 1; n < f.line && at != std::string::npos; ++n) {
                at = source.find('\n', at);
                if (at != std::string::npos) ++at;
            }
            if (at == std::string::npos || at + f.end > source.size()) continue;
            if (source.compare(at + f.start, f.end - f.start, f.old) != 0) continue;
            source.replace(at + f.start, f.end - f.start, f.replacement);
            lastLine = f.line;
            lastStart = f.start;
            ++count;
        }
        if (!count) continue;
        std::ofstream out(path, std::ios::binary | std::ios::trunc);
        if (out << source) applied += count;
    }
    pending().clear();
    return applied;
}

// Same as templateFromConcat, reading the line from disk and recording the quick fix.
// `line` and `column` are 1-based, as in a FileSpan.
inline std::string templateFromConcatAt(const std::string& path, size_t line, size_t column) {
    std::ifstream file(path);
    std::string text;
    for (size_t n = 0; n < line; ++n)
        if (!std::getline(file, text)) return "";
    if (column == 0 || column > text.size()) return "";
    size_t end = 0;
    const std::string result = templateFromConcat(text, column - 1, &end);
    if (!result.empty()) add(path, {line, column - 1, end, result, text.substr(column - 1, end - (column - 1)),
                                   "Use a template string"});
    return result;
}

}  // namespace Omniscript::FixSuggestions