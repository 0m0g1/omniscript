#pragma once
// engine/include/omniscript/extern/ExternResolver.h
//
// Expands ExternHeaderBlock statements into real declarations.
//
// Pipeline per header path:
//   ExternHeaderBlock.headerPaths
//       -> CHeaderParser   (preprocess + parse the C/C++ header)
//       -> OsEmitter       (flat .os source text)
//       -> Lexer + Parser  (re-parsed by the normal OmniScript parser)
//       -> vector<shared_ptr<Statement>>, spliced in right after the block
//
// Usage:
//   extern_support::ExternResolver resolver(cfg, sourceDir);
//   resolver.expand(statements);          // mutates in place; idempotent

#include <omniscript/extern/CHeaderParser.h>
#include <omniscript/extern/ClangHeaderParser.h>
#include <omniscript/extern/OsEmitter.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/ExternHeaderBlock.h>

#include <iosfwd>
#include <memory>
#include <string>
#include <utility>
#include <vector>

namespace Omniscript {
namespace extern_support {

struct ResolverConfig {
    // Extra header search directories (after the source file's own directory).
    std::vector<std::string> includeDirs;

    // Macros predefined for every header, e.g. { "_WIN32", "1" }.
    std::vector<std::pair<std::string, std::string>> defines;

    // Emitter options.
    EmitOptions emitOpts;

    // Print the generated .os text before re-parsing it.
    bool debugPrint = false;

    // Destination of the debug print (std::cout when null).
    std::ostream* debugOut = nullptr;

    // ---- libclang backend ----
    // Try libclang first; fall back to the hand-written CHeaderParser if it is
    // unavailable, fails, or returns nothing.
    bool preferClang = true;

    // Optional dir holding lib/clang/<ver>/include (forwarded to ClangHeaderParser).
    std::string clangToolchainDir;

    // Extra raw arguments passed to clang as-is (e.g. "-std=c++20").
    std::vector<std::string> clangExtraArgs;

    // Parse .h files as C++.
    bool clangForceCpp = false;

    // Also take declarations from the project headers the header includes (its own directory tree and
    // dependencies/<lib>/), so umbrella headers and cross-header types are emitted. System headers never are.
    bool clangFollowIncludes = true;
};

class ExternResolver {
public:
    // sourceDir: directory of the .os file being compiled (first header search location).
    ExternResolver(ResolverConfig cfg, std::string sourceDir);

    // Splices the generated declarations immediately after each unresolved
    // ExternHeaderBlock. The block is kept (and marked resolved), so calling
    // expand() again on the same statements does nothing.
    void expand(std::vector<std::shared_ptr<Statement>>& statements);

private:
    ResolverConfig m_cfg;
    std::string    m_sourceDir;
    OsEmitter      m_emitter;

    std::string findHeader(const std::string& hp) const;
    std::string readFile(const std::string& path) const;

    // Returns true if libclang produced a usable result (stored in out).
    bool parseWithClang(const std::string& fullPath, CHeaderResult& out) const;

    std::vector<std::shared_ptr<Statement>> expandOne(const ExternHeaderBlock& block);

    std::vector<std::shared_ptr<Statement>>
    parseOsText(const std::string& osSource,
                const std::string& syntheticFilename,
                const FileSpan& where) const;
};

} // namespace extern_support
} // namespace Omniscript