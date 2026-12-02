// ffi_dump.cpp - standalone tool: header in, generated OmniScript out. No engine, lexer or parser needed.
//
//   ffi_dump [--hand] [--cpp] [--no-follow] [-I dir]... [-D NAME[=VAL]]... [--root dir]... [--lib name]... header
//
//   --hand        use the hand-written CHeaderParser instead of libclang
//   --cpp         parse as C++ even for .h
//   --no-follow   only declarations written in the header itself (no project includes)
//   --root dir    extra directory tree whose headers count as "project" headers
//   --lib name    library name(s) for the extern block (default: derived from the header name)
//
// The emitted .os goes to stdout; which parser ran, and its diagnostics, go to stderr.
//
// Build (from the project root; adjust include paths / clang-c location):
//   g++ -std=c++17 -Iinclude -Idependencies/llvm/include docs/examples/tests_ffi/ffi/ffi_dump.cpp \
//       src/omniscript/extern/CHeaderParser.cpp src/omniscript/extern/ClangHeaderParser.cpp \
//       src/omniscript/extern/OsEmitter.cpp -ldl -o ffi_dump
// (on Windows with llvm-mingw clang++: drop -ldl)

#include <omniscript/extern/CHeaderParser.h>
#include <omniscript/extern/ClangHeaderParser.h>
#include <omniscript/extern/OsEmitter.h>

#include <fstream>
#include <iostream>
#include <sstream>

using namespace Omniscript::extern_support;

int main(int argc, char** argv) {
    bool hand = false, noFollow = false;
    ClangHeaderParser::Options o;
    std::vector<std::string> libs;
    std::string header;

    for (int i = 1; i < argc; ++i) {
        const std::string a = argv[i];
        auto next = [&]() -> std::string { return i + 1 < argc ? argv[++i] : std::string(); };
        if (a == "--hand")           hand = true;
        else if (a == "--cpp")       o.forceCpp = true;
        else if (a == "--no-follow") noFollow = true;
        else if (a == "-I")          o.includeDirs.push_back(next());
        else if (a.rfind("-I", 0) == 0) o.includeDirs.push_back(a.substr(2));
        else if (a == "--root")      o.ownedRoots.push_back(next());
        else if (a == "--lib")       libs.push_back(next());
        else if (a == "-D" || a.rfind("-D", 0) == 0) {
            std::string d = a == "-D" ? next() : a.substr(2);
            const auto eq = d.find('=');
            o.defines.emplace_back(eq == std::string::npos ? d : d.substr(0, eq),
                                   eq == std::string::npos ? "1" : d.substr(eq + 1));
        }
        else header = a;
    }
    if (header.empty()) { std::cerr << "usage: ffi_dump [options] header\n"; return 2; }
    o.followProjectIncludes = !noFollow;

    CHeaderResult r;
    bool usedClang = false;
    if (!hand) {
        if (!ClangHeaderParser::available())
            std::cerr << "[ffi_dump] libclang unavailable: " << ClangHeaderParser::unavailableReason() << "\n";
        else {
            ClangHeaderParser cp(header, o);
            usedClang = cp.parse(r);
            if (usedClang) std::cerr << "[ffi_dump] libclang read " << cp.includedFiles().size() << " file(s)\n";
        }
    }
    if (!usedClang) {
        std::ifstream f(header, std::ios::binary);
        if (!f) { std::cerr << "[ffi_dump] cannot open " << header << "\n"; return 1; }
        std::ostringstream ss; ss << f.rdbuf();
        CHeaderParser p(ss.str(), header);
        for (const auto& d : o.defines) p.addDefine(d.first, d.second);
        r = p.parse();
    }
    std::cerr << "[ffi_dump] parsed with " << (usedClang ? "libclang" : "CHeaderParser") << ": "
              << r.functions.size() << " functions, " << r.structs.size() << " structs, "
              << r.enums.size() << " enums, " << r.constants.size() << " constants, "
              << r.variables.size() << " variables\n";
    for (const auto& e : r.errors) std::cerr << "[ffi_dump] diagnostic: " << e << "\n";

    OsEmitter().emit(std::cout, r, libs);
    return 0;
}
