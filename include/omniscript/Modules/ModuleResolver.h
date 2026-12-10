// include/omniscript/Modules/ModuleResolver.h
#pragma once
#include <omniscript/Modules/ModuleSource.h>
#include <omniscript/Modules/PackageManifest.h>
#include <omniscript/Modules/Lockfile.h>
#include <filesystem>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <unordered_set>
#include <vector>

namespace Omniscript {

struct ResolveResult {
    std::optional<ResolvedModule> module;
    std::vector<std::string> tried;  // human-readable attempts, used in "not found" errors
    std::string error;               // empty on success
};

// Platform overlay for the standard library. For a build targeting Android the driver sets {"android"};
// for Windows {"windows", "desktop"}; for Linux {"linux", "desktop"}. A std module is then looked up in
// <root>/standard/<edition>/platform/<folder>/ (first folder first) before the shared
// <root>/standard/<edition>/ copy, so one `import std.System;` can map to a different file per target.
// Process-wide, like ModuleResolver::global(): set it before compiling, one target per process.
void setStdPlatforms(std::vector<std::string> folders);
const std::vector<std::string>& stdPlatforms();

// Directories to search for a std file, most specific first: the platform overlays, then the edition itself.
std::vector<std::filesystem::path> stdSearchDirs(const std::filesystem::path& root, const std::string& edition);

// Which package a file belongs to: the nearest omni.json above it (found once per folder and remembered).
// A package sees only itself and its own direct dependencies, so every lookup starts from the importing file.
class PackageIndex {
public:
    struct Owner {
        const PackageManifest* manifest = nullptr;  // null: no package at all
        bool owns = false;     // true: found above the importing file; false: the root manifest, used as a fallback
        std::string error;     // an omni.json above the importing file that could not be read
    };
    explicit PackageIndex(std::optional<PackageManifest> root) : root_(std::move(root)) {}
    Owner ownerOf(const std::string& importerFile);
    // The root project folder (downloaded packages live under it); empty in script mode.
    std::string rootDir() const { return root_ ? root_->root : std::string(); }
    // The omni.json directly inside `dir` (a dependency's folder), or null if it has none.
    const PackageManifest* manifestIn(const std::string& dir);

private:
    std::mutex mutex_;
    std::optional<PackageManifest> root_;
    std::map<std::string, std::optional<PackageManifest>> above_;   // importing folder -> nearest manifest above it
    std::map<std::string, std::string> aboveError_;
    std::map<std::string, std::optional<PackageManifest>> exact_;   // folder -> its own omni.json
};

class ModuleResolver {
public:
    // manifest/lock are null in single-file script mode (std + path imports only).
    ModuleResolver(std::string toolchainRoot,
                   std::optional<PackageManifest> manifest,
                   std::optional<Lockfile> lock);

    // Process-wide resolver used by ImportModule::express(). Lazily created in script mode
    // (toolchain root ".", manifest found by walking up from the cwd). The driver can call
    // configureGlobal() first to set the real toolchain root / manifest.
    static ModuleResolver& global();
    static void configureGlobal(std::string toolchainRoot,
                                std::optional<PackageManifest> manifest,
                                std::optional<Lockfile> lock);

    // What a name can reach (the importing file decides which package "own" and "dependencies" mean):
    //   std names ("std", "std.x", "std/x", "standard/1/x.os")  -> std only, never a local file or dependency
    //   path-shaped strings ("./x", "../x", absolute)            -> that file only, never a dependency
    //   unquoted dotted names                                    -> own package, then dependencies
    //   other quoted names ("json2", "json2/parser.os", "helpers") -> own package / dependency first, then a
    //     local file; if BOTH match it is an error (write "./name.os" for the file), never a silent winner.
    ResolveResult resolve(const ModuleRequest& req);

    // Cycle detection by canonical ID. Returns false if `id` is already loading.
    bool beginLoad(const ModuleId& id);
    void endLoad(const ModuleId& id);

    // Later: bytecode cache keyed by (ModuleId, contentHash).
    // std::optional<CachedModule> lookupCache(const ModuleId&, const std::string& hash);

private:
    // Two different folders must not both claim the same name@version (they would share one registry key).
    bool claimPackage(const ResolvedModule& m, std::string& error);

    std::shared_ptr<PackageIndex> packages_;
    std::unique_ptr<ModuleSource> std_, path_, package_, dependency_;
    std::map<std::string, std::string> packageRoots_;   // "name@version" -> folder
    std::unordered_set<std::string> loading_;
};

} // namespace Omniscript