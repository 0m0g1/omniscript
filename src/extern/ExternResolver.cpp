// engine/src/omniscript/extern/ExternResolver.cpp
//
// Expands ExternHeaderBlock statements into real OmniScript declarations.

#include <omniscript/extern/ExternResolver.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Driver/BuildCache.h>

#include <algorithm>
#include <iterator>
#include <cctype>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <sstream>
#include <stdexcept>

namespace fs = std::filesystem;

namespace Omniscript {
namespace extern_support {

// =============================================================================
// Construction
// =============================================================================

ExternResolver::ExternResolver(ResolverConfig cfg, std::string sourceDir)
    : m_cfg(std::move(cfg))
    , m_sourceDir(std::move(sourceDir))
    , m_emitter(m_cfg.emitOpts)
{
    // OMNISCRIPT_FFI_DEBUG=1 prints the generated declarations (same as debugPrint) without touching the CLI.
    if (const char* d = std::getenv("OMNISCRIPT_FFI_DEBUG")) { if (*d && *d != '0') m_cfg.debugPrint = true; }
}

// =============================================================================
// File helpers
// =============================================================================

std::string ExternResolver::findHeader(const std::string& hp) const {
    std::error_code ec;
    // True if the candidate exists; otherwise remembers it so creating it later forces a rebuild.
    auto found = [](const fs::path& p) {
        std::error_code e;
        if (fs::exists(p, e)) return true;
        BuildCache::global().recordMissing(p.string());
        return false;
    };

    // 1. absolute path
    {
        fs::path p(hp);
        if (p.is_absolute() && found(p)) return p.string();
    }
    // 2. relative to the .os source file
    {
        fs::path p = fs::path(m_sourceDir) / hp;
        if (found(p)) return p.lexically_normal().string();
    }
    // 3. extra include directories, in order
    for (const auto& dir : m_cfg.includeDirs) {
        fs::path p = fs::path(dir) / hp;
        if (found(p)) return p.lexically_normal().string();
    }
    // 4. relative to the working directory (project root)
    {
        fs::path cwd = fs::current_path(ec);
        if (!ec) {
            fs::path p = cwd / hp;
            if (found(p)) return p.lexically_normal().string();
        }
    }
    // 5. anywhere under <cwd>/dependencies, matching the trailing path (e.g. "GLFW/glfw3.h" or "glfw3.h")
    {
        auto lower = [](std::string v) {
            std::transform(v.begin(), v.end(), v.begin(),
                           [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
            return v;
        };
        const fs::path root = fs::current_path(ec) / "dependencies";
        const std::string wanted = lower(fs::path(hp).lexically_normal().generic_string());
        if (!wanted.empty()) BuildCache::global().recordTree(root.string());
        if (!wanted.empty() && fs::is_directory(root, ec)) {
            std::string best;
            fs::recursive_directory_iterator it(root, fs::directory_options::skip_permission_denied, ec), end;
            for (; !ec && it != end; it.increment(ec)) {
                std::error_code fec;
                if (!it->is_regular_file(fec)) continue;
                const std::string cand = lower(it->path().generic_string());
                const bool endsWith = cand.size() >= wanted.size() &&
                    cand.compare(cand.size() - wanted.size(), wanted.size(), wanted) == 0 &&
                    (cand.size() == wanted.size() || cand[cand.size() - wanted.size() - 1] == '/');
                if (endsWith) {
                    std::string full = fs::absolute(it->path(), fec).string();
                    if (best.empty() || full.size() < best.size()) best = full;
                }
            }
            if (!best.empty()) return best;
        }
    }
    return {};
}

std::string ExternResolver::readFile(const std::string& path) const {
    std::ifstream f(path, std::ios::in | std::ios::binary);
    if (!f) return {};
    std::ostringstream ss;
    ss << f.rdbuf();
    BuildCache::global().record(path);
    return ss.str();
}

// =============================================================================
// Generated .os text -> statements
// =============================================================================

std::vector<std::shared_ptr<Statement>>
ExternResolver::parseOsText(const std::string& osSource,
                            const std::string& syntheticFilename,
                            const FileSpan& where) const {
    if (osSource.empty()) return {};

    try {
        Lexer  lexer(osSource, syntheticFilename.c_str());
        Parser parser(lexer);
        return parser.parse();
    } catch (const std::exception& e) {
        // The emitter produced something the parser rejects. Report it; do not
        // let an exception escape (callers are noexcept).
        console.reportError(
            Console::INTERNAL_ERROR,
            "Failed to parse OmniScript generated from header '" + syntheticFilename + "': " + e.what(),
            "To resolve this:\n1. Re-run with --debug to print the generated declarations\n"
            "2. Check the header for constructs the FFI emitter does not support",
            where
        );
        return {};
    }
}

// =============================================================================
// libclang backend
// =============================================================================

bool ExternResolver::parseWithClang(const std::string& fullPath, CHeaderResult& out) const {
    // Escape hatch for comparing the two parsers: OMNISCRIPT_NO_CLANG=1 forces CHeaderParser.
    if (const char* nc = std::getenv("OMNISCRIPT_NO_CLANG")) { if (*nc && *nc != '0') return false; }

    if (!ClangHeaderParser::available()) {
        if (m_cfg.debugPrint) {
            std::ostream& dbg = m_cfg.debugOut ? *m_cfg.debugOut : std::cout;
            dbg << "// [ExternResolver] libclang unavailable ("
                << ClangHeaderParser::unavailableReason()
                << "); using built-in CHeaderParser\n";
        }
        return false;
    }

    ClangHeaderParser::Options o;
    o.defines      = m_cfg.defines;
    o.extraArgs    = m_cfg.clangExtraArgs;
    o.toolchainDir = m_cfg.clangToolchainDir;
    o.forceCpp     = m_cfg.clangForceCpp;
    o.followProjectIncludes = m_cfg.clangFollowIncludes;

    // A header under dependencies/<lib>/ owns that whole library tree: its sibling headers are "project" headers.
    {
        std::error_code ec;
        const fs::path deps = fs::current_path(ec) / "dependencies";
        const fs::path abs  = fs::absolute(fullPath, ec);
        const fs::path rel  = abs.lexically_relative(deps);
        if (!ec && !rel.empty() && std::distance(rel.begin(), rel.end()) > 1) {
            const std::string first = rel.begin()->string();
            if (first != ".." && first != "." && first != "toolchain" && first != "llvm")
                o.ownedRoots.push_back((deps / first).string());
        }
    }

    // Mirror findHeader()'s search order so nested #includes resolve the same way.
    // (ClangHeaderParser already adds the header's own directory.)
    if (!m_sourceDir.empty()) o.includeDirs.push_back(m_sourceDir);
    for (const auto& d : m_cfg.includeDirs) o.includeDirs.push_back(d);
    {
        std::error_code ec;
        fs::path cwd = fs::current_path(ec);
        if (!ec) {
            o.includeDirs.push_back(cwd.string());
            fs::path deps = cwd / "dependencies";
            if (fs::is_directory(deps, ec)) o.includeDirs.push_back(deps.string());
        }
    }

    ClangHeaderParser cp(fullPath, std::move(o));
    CHeaderResult r;
    if (!cp.parse(r)) return false;

    // Track every file clang read so edits to nested includes invalidate the build cache.
    for (const auto& f : cp.includedFiles()) BuildCache::global().record(f);

    // An empty result (e.g. an umbrella header that only #includes others, or a failed
    // parse) lets the fallback parser try instead.
    const bool empty = r.functions.empty() && r.variables.empty() && r.structs.empty() &&
                       r.enums.empty() && r.typedefs.empty() && r.constants.empty();
    if (empty) return false;

    out = std::move(r);
    return true;
}

// =============================================================================
// expandOne
// =============================================================================

std::vector<std::shared_ptr<Statement>>
ExternResolver::expandOne(const ExternHeaderBlock& block) {
    std::vector<std::shared_ptr<Statement>> out;

    for (const auto& hp : block.headerPaths) {
        const std::string fullPath = findHeader(hp);
        if (fullPath.empty()) {
            console.reportError(
                Console::INTERNAL_ERROR,
                "Header not found: '" + hp + "'",
                "To resolve this:\n1. Check the path in the extern declaration\n"
                "2. Use a path relative to the .os file or an absolute path",
                block.getSpan()
            );
            continue;
        }

        CHeaderResult cResult;
        const bool usedClang = m_cfg.preferClang && parseWithClang(fullPath, cResult);

        if (!usedClang) {
            const std::string headerSrc = readFile(fullPath);
            if (headerSrc.empty()) {
                console.reportError(
                    Console::INTERNAL_ERROR,
                    "Could not read header: '" + fullPath + "'",
                    "To resolve this:\n1. Check file permissions\n2. Make sure the header is not empty",
                    block.getSpan()
                );
                continue;
            }

            CHeaderParser cParser(headerSrc, fullPath);
            for (const auto& d : m_cfg.defines) cParser.addDefine(d.first, d.second);
            cResult = cParser.parse();
        }

        if (m_cfg.debugPrint) {
            std::ostream& dbg = m_cfg.debugOut ? *m_cfg.debugOut : std::cout;
            dbg << "// [ExternResolver] " << hp << " parsed with "
                << (usedClang ? "libclang" : "CHeaderParser") << '\n';
        }

        for (const auto& err : cResult.errors)
            { std::ostringstream ws; ws << "[ExternResolver] header warning (" << hp << "): " << err; console.reportWarning(ws.str(), FileSpan{}); }

        std::ostringstream oss;
        m_emitter.emit(oss, cResult, block.libraryPaths);
        const std::string osText = oss.str();

        if (m_cfg.debugPrint) {
            std::ostream& dbg = m_cfg.debugOut ? *m_cfg.debugOut : std::cout;
            dbg << "\n// " << std::string(72, '=') << '\n'
                << "// [ExternResolver] generated .os for: " << hp << '\n'
                << "// " << std::string(72, '=') << '\n'
                << osText << '\n';
        }

        auto nodes = parseOsText(osText, "<ffi:" + hp + ">", block.getSpan());
        for (auto& n : nodes) out.push_back(std::move(n));
    }
    return out;
}

// =============================================================================
// expand
// =============================================================================

void ExternResolver::expand(std::vector<std::shared_ptr<Statement>>& statements) {
    std::vector<std::shared_ptr<Statement>> result;
    result.reserve(statements.size() * 2);

    for (auto& stmt : statements) {
        if (!stmt) continue;

        auto block = std::dynamic_pointer_cast<ExternHeaderBlock>(stmt);
        if (block && !block->resolved) {
            block->resolved = true;          // set first: never expand twice
            result.push_back(stmt);          // keep the block itself
            auto generated = expandOne(*block);
            for (auto& g : generated) result.push_back(std::move(g));
        } else {
            result.push_back(std::move(stmt));
        }
    }
    statements = std::move(result);
}

} // namespace extern_support
} // namespace Omniscript