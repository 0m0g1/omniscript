#pragma once
// --safety-check: finds `name.value` where no check of `name` is visible earlier in the same function.
// It reads the source text, so it is a hint: it does not follow branches.
#include <fstream>
#include <regex>
#include <string>
#include <vector>

namespace Omniscript::NullCheckLint {

// The name used before `.value` on `line` (1-based) when nothing above checks it, else "".
inline std::string uncheckedValue(const std::string& path, size_t line) {
    std::ifstream file(path);
    std::vector<std::string> lines;
    std::string text;
    while (lines.size() < line && std::getline(file, text)) lines.push_back(text.substr(0, text.find("//")));
    if (line == 0 || lines.size() < line) return "";

    static const std::regex use(R"(([A-Za-z_][A-Za-z0-9_.]*)\.value\b(?!Or))");
    static const std::regex functionStart(R"(\b(function|fn|constructor)\b)");
    std::smatch found;
    if (!std::regex_search(lines.back(), found, use)) return "";
    const std::string name = found[1];

    std::string escaped;
    for (char c : name) {
        if (c == '.') escaped += '\\';
        escaped += c;
    }
    const std::regex checked("\\b" + escaped + R"(\s*(!=|==)\s*(null|nullptr)\b|\b(null|nullptr)\s*(!=|==)\s*)" +
                             escaped + "\\b");
    for (size_t i = lines.size(); i-- > 0;) {
        if (std::regex_search(lines[i], checked)) return "";
        if (std::regex_search(lines[i], functionStart)) break;
    }
    return name;
}

}  // namespace Omniscript::NullCheckLint