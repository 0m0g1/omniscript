#pragma once
// include/omniscript/extern/ClangHeaderParser.h
//
// libclang-backed C/C++ header parser for OmniScript's `extern` FFI system.
// Produces the same CHeaderResult as the hand-written CHeaderParser, so ExternResolver and
// OsEmitter work unchanged. libclang is loaded at run time (LoadLibrary / dlopen): if it is not
// there, available() is false and callers fall back to CHeaderParser.

#include <omniscript/extern/CHeaderParser.h>

#include <string>
#include <utility>
#include <vector>

namespace Omniscript {
namespace extern_support {

class ClangHeaderParser {
public:
    struct Options {
        std::vector<std::string> includeDirs;                        // -I
        std::vector<std::pair<std::string, std::string>> defines;    // -DNAME=VALUE
        std::vector<std::string> extraArgs;                          // passed to clang as-is
        std::string toolchainDir;                                    // optional: dir holding lib/clang/<ver>/include
        bool        forceCpp = false;                                // parse as C++ even for .h
        // Declarations from headers under the parsed header's own directory, or under any of ownedRoots,
        // are returned too (not just the ones written in the file itself). System headers never are.
        bool                     followProjectIncludes = true;
        std::vector<std::string> ownedRoots;                         // extra directory trees treated as "project" headers
    };

    ClangHeaderParser(std::string filePath, Options opts);

    // True if libclang could be loaded. Otherwise unavailableReason() says why.
    static bool        available();
    static std::string unavailableReason();

    // Parses the file. Returns false if libclang is unavailable or no translation unit could be built;
    // diagnostics worth showing land in out.errors. Declarations are returned for the file itself and
    // for the project headers it includes (see Options::followProjectIncludes), never for system headers.
    bool parse(CHeaderResult& out);

    // Every file the last parse() read (the header and everything it included); for build-cache tracking.
    const std::vector<std::string>& includedFiles() const { return m_included; }

private:
    std::string              m_path;
    Options                  m_opts;
    std::vector<std::string> m_included;
};

} // namespace extern_support
} // namespace Omniscript