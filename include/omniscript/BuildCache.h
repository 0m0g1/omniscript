// include/omniscript/BuildCache.h
#pragma once
#include <map>
#include <mutex>
#include <optional>
#include <set>
#include <string>
#include <vector>

namespace Omniscript {

struct CachedBuild {
    std::string object;   // native object file bytes
    std::string entry;    // symbol to call
};

// Whole-program cache for the JIT (and, later, AOT).
class BuildCache {
public:
    static BuildCache& global();

    // Where the cache lives: `custom` if given, else <project>/.oscache (nearest
    // omni.json above the entry file), else a per-user folder.
    static std::string directoryFor(const std::string& entryFile, const std::string& custom);

    // Deletes the cache entries in `cacheDir` (nothing else). Returns how many.
    static size_t clear(const std::string& cacheDir);

    // Starts a build. `settings` picks the entry. `compilerStamp` is stored in it,
    // so a rebuilt compiler overwrites the entry instead of adding another.
    void begin(const std::string& cacheDir, const std::vector<std::string>& settings,
               const std::string& compilerStamp);

    // Records a file the compiler read, (hashes its raw bytes).
    void record(const std::string& path);

    // Records a path that was searched and not found: if it appears, rebuild.
    void recordMissing(const std::string& path);

    // Records the list of files under `dir`, for searches that scan a whole tree.
    void recordTree(const std::string& dir);

    // Returns the cached build only if nothing recorded has changed.
    // `loadLibs` also loads the libraries the compile had loaded (JIT).
    std::optional<CachedBuild> load(bool loadLibs = true) const;

    // Saves the object and the files recorded since begin(). Failures are ignored.
    void store(const CachedBuild& build);

    bool active() const;

    // Deactivates the cache (each build starts from a clean state).
    void reset();

private:
    mutable std::mutex mutex_;
    std::string dir_;                           // empty = inactive
    std::string stamp_;                         // sha256 of the compiler stamp
    std::set<std::string> startLibs_;           // libraries already loaded at begin()
    std::map<std::string, std::string> deps_;   // absolute path -> sha256
    std::set<std::string> missing_;
    std::map<std::string, std::string> trees_;  // absolute dir -> sha256 of its file list
};

} // namespace Omniscript
