#pragma once
// Narrows a warning to the offending token or expression, so editors underline only that.
// Lines and columns are 1-based byte positions and the returned end column is exclusive.
#include <cctype>
#include <fstream>
#include <string>

namespace Omniscript::WarningRange {

inline bool isWord(char c) {
    return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || static_cast<unsigned char>(c) >= 0x80;
}

// Index one past the token that starts at `i`.
inline size_t tokenEnd(const std::string& line, size_t i) {
    if (i >= line.size()) return line.size();
    if (line[i] == '"' || line[i] == '\'' || line[i] == '`') {
        for (size_t j = i + 1; j < line.size(); ++j) {
            if (line[j] == '\\') ++j;
            else if (line[j] == line[i]) return j + 1;
        }
        return line.size();
    }
    if (!isWord(line[i])) return i + 1;
    while (i < line.size() && isWord(line[i])) ++i;
    return i;
}

// `startColumn` and `lastColumn` are where the span's first and last tokens begin. A span over several
// lines (`oneLine` false), such as a whole `match`, is narrowed to its first token.
inline size_t endColumn(const std::string& path, size_t lineNumber, size_t startColumn,
                        size_t lastColumn, bool oneLine) {
    std::ifstream file(path);
    std::string line;
    for (size_t n = 0; n < lineNumber; ++n)
        if (!std::getline(file, line)) return startColumn + 1;
    if (!line.empty() && line.back() == '\r') line.pop_back();
    if (startColumn == 0 || startColumn > line.size()) return startColumn + 1;
    const bool useLast = oneLine && lastColumn >= startColumn && lastColumn <= line.size();
    return tokenEnd(line, (useLast ? lastColumn : startColumn) - 1) + 1;
}

}  // namespace Omniscript::WarningRange