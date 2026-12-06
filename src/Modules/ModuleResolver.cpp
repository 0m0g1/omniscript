// src/Modules/ModuleResolver.cpp
#include <omniscript/Modules/ModuleResolver.h>
#include <omniscript/Modules/Sha256.h>
#include <omniscript/BuildCache.h>
#include <omniscript/utils.h>
#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <mutex>

namespace Omniscript {

namespace fs = std::filesystem;

namespace {

bool startsWith(const std::string& s, const std::string& prefix) { return s.rfind(prefix, 0) == 0; }

std::string toLower(std::string s) {
    for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

std::string dottedToPath(std::string s) {
    std::replace(s.begin(), s.end(), '.', '/');
    return s;
}

std::string stripOsExtension(const std::string& s) {
    if (s.size() > 3 && s.compare(s.size() - 3, 3, ".os") == 0) return s.substr(0, s.size() - 3);
    return s;
}

std::string hashContent(const std::string& text) { return "sha256-" + sha256Hex(text); }

bool readSource(const fs::path& p, std::string& out) {
    try { out = readFile(p.string()); return true; }
    catch (const std::exception&) { out.clear(); return false; }
}

// Returns the first candidate that is a regular file, logging every attempt for the error message.
std::optional<fs::path> firstExisting(const std::vector<fs::path>& candidates, std::vector<std::string>& tried) {
    for (const auto& c : candidates) {
        std::error_code ec;
        const bool ok = fs::is_regular_file(c, ec);
        tried.push_back("  " + c.generic_string() + (ok ? "  (found)" : ""));
        if (ok) return c;
        BuildCache::global().recordMissing(c.string());
    }
    return std::nullopt;
}

std::optional<ResolvedModule> load(const fs::path& file, const ModuleId& id, std::vector<std::string>& tried) {
    ResolvedModule m;
    if (!readSource(file, m.sourceText)) {
        tried.push_back("  " + file.generic_string() + "  (found but could not be read)");
        return std::nullopt;
    }
    m.id = id;
    m.displayPath = file.generic_string();
    m.contentHash = hashContent(m.sourceText);
    BuildCache::global().record(file.string());
    return m;
}

// <dir>/<rest>.os and <dir>/<rest>/mod.os (module with submodules)
void addModuleCandidates(std::vector<fs::path>& out, const fs::path& dir, const std::string& rest) {
    out.push_back(dir / (rest + ".os"));
    out.push_back(dir / rest / "mod.os");
}

fs::path importerDirOf(const ModuleRequest& req) {
    return req.importerFile.empty() ? fs::path() : fs::path(req.importerFile).parent_path();
}

// Explicit file imports: import "./helpers.os";
class PathSource : public ModuleSource {
public:
    std::string describe() const override { return "explicit path"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        if (!req.isPath) return std::nullopt;

        std::vector<fs::path> candidates;
        const fs::path given(req.name);
        const fs::path dir = importerDirOf(req);

        // 1. cwd-relative (absolute paths pass through here unchanged).
        candidates.push_back(given);

        // 2. importer-relative, then every ancestor of the importer's dir.
        //    Handles the "<project-root>/browser/main.os imports
        //    'browser/browser.os'" idiom: the target sits at
        //    <project-root>/browser/browser.os, which is one level ABOVE
        //    the importer's directory. First hit wins, so the closest path
        //    shadows anything farther up.
        if (!dir.empty() && given.is_relative()) {
            fs::path up = dir;
            for (;;) {
                candidates.push_back(up / given);
                const fs::path parent = up.parent_path();
                if (parent.empty() || parent == up) break;   // reached root
                up = parent;
            }
        }

        // 3. Try "<candidate>.os" for extension-less imports.
        if (given.extension().empty()) {
            const size_t n = candidates.size();
            for (size_t i = 0; i < n; ++i)
                candidates.push_back(candidates[i].string() + ".os");
        }

        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;

        std::error_code ec;
        ModuleId id{"path", "", fs::weakly_canonical(*found, ec).generic_string()};
        return load(*found, id, tried);
    }
};

// std.* (logical) and std/* (legacy path form) -> <root>/standard/<edition>/...
class StdSource : public ModuleSource {
public:
    StdSource(std::string root, std::string edition)
        : root_(std::move(root)), edition_(std::move(edition)) {}

    std::string describe() const override { return "std (edition " + edition_ + ")"; }

    std::optional<ResolvedModule> resolve(const ModuleRequest& req,
                                          std::vector<std::string>& tried) override {
        std::string rest;
        std::string edition = edition_;
        bool explicitEdition = false;

        auto parseAfter = [&](const std::string& after) {
            rest = after;
            explicitEdition = false;
            const size_t slash = after.find_first_of("/\\");
            if (slash == std::string::npos) return;
            const std::string first = after.substr(0, slash);
            if (first.empty()) return;
            const bool isVersion = std::all_of(first.begin(), first.end(),
                [](char c){ return std::isdigit(static_cast<unsigned char>(c)); });
            if (isVersion) {
                edition = first;
                explicitEdition = true;
                rest = after.substr(slash + 1);
            }
        };

        if (req.isPath) {
            if (startsWith(req.name, "std/") || startsWith(req.name, "std\\"))
                parseAfter(req.name.substr(4));
            else if (startsWith(req.name, "standard/") || startsWith(req.name, "standard\\"))
                parseAfter(req.name.substr(9));
            else
                return std::nullopt;
        } else if (req.name == "std") {
            rest = "std";
        } else if (startsWith(req.name, "std.")) {
            rest = dottedToPath(req.name.substr(4));
        } else {
            return std::nullopt;
        }

        rest = stripOsExtension(rest);

        if (!explicitEdition) {
            const std::string latest = latestEdition(fs::path(root_));
            edition = latest.empty() ? edition_ : latest;
        }

        std::vector<fs::path> candidates;
        std::vector<std::string> spellings{rest};
        if (toLower(rest) != rest) spellings.push_back(toLower(rest));
        const std::vector<fs::path> dirs = stdSearchDirs(fs::path(root_), edition);   // platform overlays first
        for (const auto& sp : spellings)
            for (const auto& dir : dirs)
                addModuleCandidates(candidates, dir, sp);

        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;
        return load(*found, ModuleId{"std", edition, rest}, tried);
    }

private:
    std::string root_, edition_;
};

// The current package's own modules: <manifest.name>.util -> <root>/src/util.os
class PackageSource : public ModuleSource {
public:
    explicit PackageSource(PackageManifest m) : manifest_(std::move(m)) {}
    std::string describe() const override { return "package '" + manifest_.name + "'"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        if (req.isPath || manifest_.name.empty()) return std::nullopt;
        const std::string prefix = manifest_.name + ".";
        if (!startsWith(req.name, prefix)) return std::nullopt;
        const std::string rest = dottedToPath(req.name.substr(prefix.size()));
        std::vector<fs::path> candidates;
        addModuleCandidates(candidates, fs::path(manifest_.root) / "src", rest);
        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;
        return load(*found, ModuleId{manifest_.name, manifest_.version, rest}, tried);
    }
private:
    PackageManifest manifest_;
};

// Manifest dependencies. Only `path` dependencies work today; registry/url/git are reserved.
class DependencySource : public ModuleSource {
public:
    DependencySource(PackageManifest m, std::optional<Lockfile> l) : manifest_(std::move(m)), lock_(std::move(l)) {}
    std::string describe() const override { return "dependencies"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        if (req.isPath) return std::nullopt;
        const auto dot = req.name.find('.');
        const std::string alias = req.name.substr(0, dot);
        auto it = manifest_.dependencies.find(alias);
        if (it == manifest_.dependencies.end()) return std::nullopt;
        const Dependency& dep = it->second;
        if (dep.kind != Dependency::Kind::Path) {
            tried.push_back("  dependency '" + alias + "': registry/url/git sources are not supported yet");
            return std::nullopt;
        }
        const std::string rest = dot == std::string::npos ? "mod" : dottedToPath(req.name.substr(dot + 1));
        std::vector<fs::path> candidates;
        addModuleCandidates(candidates, fs::path(manifest_.root) / dep.location / "src", rest);
        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;
        // TODO: read the dependency's own omni.json for its real name/version; verify integrity via lock_
        return load(*found, ModuleId{dep.package.empty() ? alias : dep.package, "path", rest}, tried);
    }
private:
    PackageManifest manifest_;
    std::optional<Lockfile> lock_;
};

// One module per standard-library file. The same file can be reached under different spellings (`Fs.os` /
// `fs.os`) and from different copies of the library (the repo's standard/ via a cwd-relative import, the
// toolchain's via std/ or standard/ imports). Each gets the id `std/<edition>/<path under the edition>`, and a
// file that is already known (same file on disk) keeps the id it was first given, so it is loaded only once.
std::optional<ModuleId> stdIdentityFromPath(const fs::path& file) {
    std::vector<std::string> parts;
    for (const auto& c : file.lexically_normal()) {
        const std::string part = c.generic_string();
        if (!part.empty() && part != "/" && part != "\\") parts.push_back(part);
    }
    for (size_t i = 0; i + 2 < parts.size(); ++i) {
        if (toLower(parts[i]) != "standard") continue;
        const std::string& ed = parts[i + 1];
        if (ed.empty() || !std::all_of(ed.begin(), ed.end(), [](char c) { return std::isdigit(static_cast<unsigned char>(c)); })) continue;
        size_t j = i + 2;
        if (toLower(parts[j]) == "platform" && j + 2 < parts.size()) j += 2;   // platform/<folder>/ overlay
        std::string rest;
        for (; j < parts.size(); ++j) {
            std::string seg = parts[j];
            if (j + 1 == parts.size()) {
                seg = stripOsExtension(seg);
                if (seg == "mod" && !rest.empty()) break;   // dir/mod.os is the module `dir`
            }
            if (!rest.empty()) rest += "/";
            rest += seg;
        }
        if (rest.empty()) continue;
        return ModuleId{"std", ed, rest};
    }
    return std::nullopt;
}

void unifyStdIdentity(ResolvedModule& m) {
    static std::mutex mu;
    static std::vector<std::pair<fs::path, ModuleId>> known;
    const auto derived = stdIdentityFromPath(fs::path(m.displayPath));
    if (!derived) return;
    std::lock_guard<std::mutex> lock(mu);
    std::error_code ec;
    for (const auto& [path, id] : known) {
        if (fs::equivalent(path, fs::path(m.displayPath), ec)) { m.id = id; return; }
        ec.clear();
    }
    m.id = *derived;
    known.emplace_back(fs::path(m.displayPath), *derived);
}

std::unique_ptr<ModuleResolver>& globalSlot() {
    static std::unique_ptr<ModuleResolver> instance;
    return instance;
}

} // namespace

// --watch support. When the supervisor sets OMNISCRIPT_DEPS_FILE, every source file the compiler pulls in
// (resolved modules here, `include`d headers from the parser) is appended to that file so the watcher can
// follow imports and not just the files named on the command line. A no-op in every normal run.
void recordWatchDependency(const std::string& path) {
    const char* file = std::getenv("OMNISCRIPT_DEPS_FILE");
    if (!file || !*file || path.empty()) return;
    static std::mutex m;
    std::lock_guard<std::mutex> lock(m);
    std::ofstream out(file, std::ios::app);
    if (out) out << path << '\n';
}

namespace {
std::vector<std::string>& platformSlot() {
    static std::vector<std::string> folders;
    return folders;
}
} // namespace

void setStdPlatforms(std::vector<std::string> folders) { platformSlot() = std::move(folders); }
const std::vector<std::string>& stdPlatforms() { return platformSlot(); }

std::vector<fs::path> stdSearchDirs(const fs::path& root, const std::string& edition) {
    const fs::path base = root / "standard" / edition;
    std::vector<fs::path> dirs;
    for (const auto& folder : platformSlot()) dirs.push_back(base / "platform" / folder);
    dirs.push_back(base);
    return dirs;
}

ModuleResolver::ModuleResolver(std::string toolchainRoot,
                               std::optional<PackageManifest> manifest,
                               std::optional<Lockfile> lock) {
    const std::string edition = manifest ? manifest->edition : "1";
    // std first: std/ and standard/ can't be shadowed by a ./std in cwd.
    sources_.push_back(std::make_unique<StdSource>(std::move(toolchainRoot), edition));
    sources_.push_back(std::make_unique<PathSource>());
    if (manifest) {
        sources_.push_back(std::make_unique<PackageSource>(*manifest));
        sources_.push_back(std::make_unique<DependencySource>(*manifest, std::move(lock)));
    }
}

void ModuleResolver::configureGlobal(std::string toolchainRoot,
                                     std::optional<PackageManifest> manifest,
                                     std::optional<Lockfile> lock) {
    globalSlot() = std::make_unique<ModuleResolver>(std::move(toolchainRoot), std::move(manifest), std::move(lock));
}

ModuleResolver& ModuleResolver::global() {
    if (!globalSlot()) {
        std::string error;
        // Anchored at the toolchain root, not cwd.
        const fs::path root = toolchainRoot().empty()
            ? fs::current_path()
            : toolchainRoot();
        auto manifest = findManifest(root.string(), error);
        if (!manifest && !error.empty()) std::cerr << "warning: ignoring package manifest: " << error << "\n";
        configureGlobal(root.string(), std::move(manifest), std::nullopt);
    }
    return *globalSlot();
}

ResolveResult ModuleResolver::resolve(const ModuleRequest& req) {
    ResolveResult result;
    for (auto& src : sources_) {
        result.tried.push_back("[" + src->describe() + "]");
        if (auto m = src->resolve(req, result.tried)) {
            unifyStdIdentity(*m);
            recordWatchDependency(m->displayPath);
            result.module = std::move(m);
            return result;
        }
    }
    result.error = "Module '" + req.name + "' not found.";
    return result;
}

bool ModuleResolver::beginLoad(const ModuleId& id) { return loading_.insert(id.toString()).second; }
void ModuleResolver::endLoad(const ModuleId& id) { loading_.erase(id.toString()); }

} // namespace Omniscript