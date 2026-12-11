// include/omniscript/Formatter.h
#pragma once

#include <string>
#include <vector>

namespace Omniscript {

enum class GenericsStyle {
    Keep,      // leave `function f<T>(...)` / `<T> function f(...)` as written
    Leading,   // <T ...>\nfunction f(...)
    Trailing   // function f<T ...>(...)
};

// Optional `;` at the end of a statement.
//   Keep: leave statements as written.
//   Add:  append a missing `;` to simple statements only (let/const, assignments, calls, return, break, continue,
//         delete, import, include) that end their line. Never after `}`, never on declarations with bodies.
// There is deliberately no Remove yet: without a `;`, a line starting with `(`, `[`, `+`, `-`, `*` or `&` is ambiguous
// (it could continue the previous statement), so dropping one can change what the program means.
enum class SemicolonStyle {
    Keep,
    Add,
    // Remove,   // not implemented: needs a way to tell when the next line cannot continue the statement
};

struct FormatOptions {
    GenericsStyle generics = GenericsStyle::Keep;
    int indentWidth = 4;
    int maxBlankLines = 2;
    // Run the real parser and join line breaks that fall inside a single statement
    // (`let\ntext\n:\nchar*\n=\n"x"` -> `let text: char* = "x"`). Falls back to layout-only if the text doesn't parse.
    bool useParser = true;
    SemicolonStyle semicolons = SemicolonStyle::Keep;   // Add also needs the parser, and does nothing if the text doesn't parse
};

// Formats one source text. No output files; with `useParser` the parser may read files the text includes/imports.
std::string formatSource(const std::string& source, const FormatOptions& options = {});

// Handles `--format <paths...>`, `--format-all <root.os>`, `--check`, `--write`, `--generics <keep|leading|trailing>`, `--no-parser`, `--semicolons <keep|add>`.
// `skipDirs`: folders never formatted by --format-all (e.g. the toolchain / standard library).
// Returns the process exit code.
int runFormatCli(int argc, char* argv[], const std::vector<std::string>& skipDirs = {});

} // namespace Omniscript