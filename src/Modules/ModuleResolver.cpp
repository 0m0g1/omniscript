// src/Modules/ModuleResolver.cpp
#include <omniscript/Modules/ModuleResolver.h>
#include <omniscript/Modules/Sha256.h>
#include <omniscript/Driver/BuildCache.h>
#include <omniscript/Modules/PkgFetch.h>
#include <omniscript/Core/utils.h>
#include <algorithm>
#include <cctype>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <mutex>
#include <unordered_map>
#include <utility>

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

std::string packageVersion(const PackageManifest& m) { return m.version.empty() ? "0" : m.version; }

// The name a file under <root>/src has as a package module, as `import "<package>.<name>"` would spell it
// (dots shown as '/'): src/mod.os -> "mod", src/a/mod.os -> "a", src/a/b.os -> "a/b". Nothing for other files.
std::optional<std::string> packageModuleName(const fs::path& file, const fs::path& root) {
    if (file.extension() != ".os") return std::nullopt;
    std::error_code ec;
    const fs::path rel = fs::relative(fs::weakly_canonical(file, ec), fs::weakly_canonical(root / "src", ec), ec);
    if (ec || rel.empty()) return std::nullopt;
    std::vector<std::string> parts;
    for (const auto& c : rel) {
        const std::string s = c.generic_string();
        if (s == "..") return std::nullopt;   // not under src/
        if (!s.empty() && s != ".") parts.push_back(s);
    }
    if (parts.empty()) return std::nullopt;
    parts.back() = stripOsExtension(parts.back());
    if (parts.back() == "mod" && parts.size() > 1) parts.pop_back();   // dir/mod.os is the module `dir`
    std::string name;
    for (const auto& p : parts) name += (name.empty() ? "" : "/") + p;
    return name;
}

// File imports: import "./helpers.os"; and the local-file fallback of bare quoted names.
class PathSource : public ModuleSource {
public:
    explicit PathSource(std::shared_ptr<PackageIndex> packages) : packages_(std::move(packages)) {}
    std::string describe() const override { return "explicit path"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        std::vector<fs::path> candidates;
        const fs::path given(req.name);
        const fs::path dir = importerDirOf(req);

        // A file inside a package only searches inside that package: its folder is the last ancestor tried.
        const PackageIndex::Owner owner = packages_->ownerOf(req.importerFile);
        const bool inPackage = owner.owns && owner.manifest;
        const fs::path packageRoot = inPackage ? fs::path(owner.manifest->root) : fs::path();

        // 1. cwd-relative (absolute paths pass through here unchanged). Skipped inside a package: the result
        //    would depend on where the compiler was started.
        if (!inPackage || given.is_absolute() || dir.empty()) candidates.push_back(given);

        // 2. importer-relative, then every ancestor of the importer's dir (up to the package root).
        //    Handles the "<project-root>/browser/main.os imports 'browser/browser.os'" idiom: the target sits
        //    one level ABOVE the importer's directory. First hit wins, so the closest path shadows the rest.
        if (!dir.empty() && given.is_relative()) {
            fs::path up = dir;
            for (;;) {
                candidates.push_back(up / given);
                std::error_code ec;
                if (inPackage && fs::equivalent(up, packageRoot, ec)) break;   // never above the package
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
        auto m = load(*found, id, tried);
        if (m) adoptPackageIdentity(*m);
        return m;
    }
private:
    // A file under <package>/src is the module `import "<package>.<name>"` would find, so it gets that
    // identity (and package root) when reached by path too: both spellings then load the file once.
    void adoptPackageIdentity(ResolvedModule& m) const {
        const PackageIndex::Owner owner = packages_->ownerOf(m.displayPath);
        if (!owner.owns || !owner.manifest || owner.manifest->name.empty()) return;
        const PackageManifest& pkg = *owner.manifest;
        const auto name = packageModuleName(fs::path(m.displayPath), fs::path(pkg.root));
        if (!name) return;
        m.id = ModuleId{pkg.name, packageVersion(pkg), *name};
        m.packageRoot = pkg.root;
    }
    std::shared_ptr<PackageIndex> packages_;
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

// The importing file's own package: <name>.util -> <root>/src/util.os, <name> -> <root>/src/mod.os
class PackageSource : public ModuleSource {
public:
    explicit PackageSource(std::shared_ptr<PackageIndex> packages) : packages_(std::move(packages)) {}
    std::string describe() const override { return "own package"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        const PackageIndex::Owner owner = packages_->ownerOf(req.importerFile);
        if (!owner.error.empty()) tried.push_back("  ignoring an omni.json above the importing file: " + owner.error);
        if (!owner.manifest || owner.manifest->name.empty()) return std::nullopt;
        const PackageManifest& pkg = *owner.manifest;
        std::string rest;
        if (req.name == pkg.name) rest = "mod";
        else if (startsWith(req.name, pkg.name + ".")) rest = dottedToPath(req.name.substr(pkg.name.size() + 1));
        else return std::nullopt;
        std::vector<fs::path> candidates;
        addModuleCandidates(candidates, fs::path(pkg.root) / "src", rest);
        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;
        auto m = load(*found, ModuleId{pkg.name, packageVersion(pkg), rest}, tried);
        if (m) m->packageRoot = pkg.root;
        return m;
    }
private:
    std::shared_ptr<PackageIndex> packages_;
};

// The direct dependencies of the importing file's package. `path` and `url` dependencies work;
// registry/git are reserved. A dependency's real name and version come from its own omni.json.
class DependencySource : public ModuleSource {
public:
    explicit DependencySource(std::shared_ptr<PackageIndex> packages) : packages_(std::move(packages)) {}
    std::string describe() const override { return "dependencies"; }
    std::optional<ResolvedModule> resolve(const ModuleRequest& req, std::vector<std::string>& tried) override {
        const PackageIndex::Owner owner = packages_->ownerOf(req.importerFile);
        if (!owner.manifest) return std::nullopt;
        auto dot = req.name.find('.');
        std::string alias = req.name.substr(0, dot);
        auto it = owner.manifest->dependencies.find(alias);
        if (it == owner.manifest->dependencies.end()) {
            // "owner/repo[/module]" names a GitHub dependency; it arrives here as "owner.repo[.module]".
            for (auto d = owner.manifest->dependencies.begin(); d != owner.manifest->dependencies.end(); ++d) {
                const std::string full = githubName(d->second);
                if (full.empty() || (lowered(req.name) != full && !startsWith(lowered(req.name), full + "."))) continue;
                it = d;
                alias = d->first;
                dot = req.name.size() == full.size() ? std::string::npos : full.size();
                break;
            }
        }
        if (it == owner.manifest->dependencies.end()) return std::nullopt;
        const Dependency& dep = it->second;
        if (dep.kind != Dependency::Kind::Path && dep.kind != Dependency::Kind::Url) {
            tried.push_back("  dependency '" + alias + "': registry/git sources are not supported yet");
            return std::nullopt;
        }
        const std::string rest = dot == std::string::npos ? "mod" : dottedToPath(req.name.substr(dot + 1));
        fs::path depRoot = (fs::path(owner.manifest->root) / dep.location).lexically_normal();
        if (dep.kind == Dependency::Kind::Url) {
            depRoot = packageStoreDir(packages_->rootDir(), dep.integrity);
            if (!verified(depRoot, dep.integrity)) {
                tried.push_back("  dependency '" + alias + "': not downloaded or modified (run `os pkg install`)");
                return std::nullopt;
            }
        }
        std::vector<fs::path> candidates;
        addModuleCandidates(candidates, depRoot / "src", rest);
        auto found = firstExisting(candidates, tried);
        if (!found) return std::nullopt;

        std::string name = dep.package.empty() ? alias : dep.package;
        std::string version = "path";
        if (const PackageManifest* own = packages_->manifestIn(depRoot.string())) {
            if (!own->name.empty()) name = own->name;
            version = packageVersion(*own);
        }
        auto m = load(*found, ModuleId{name, version, rest}, tried);
        if (m) m->packageRoot = depRoot.string();
        return m;
    }
private:
    static std::string lowered(std::string s) {
        for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        return s;
    }
    // "owner.repo" (lower case) for a GitHub url dependency, else "".
    static std::string githubName(const Dependency& dep) {
        const std::string prefix = "https://github.com/";
        if (dep.kind != Dependency::Kind::Url || !startsWith(dep.location, prefix)) return "";
        const auto slash = dep.location.find('/', prefix.size());
        if (slash == std::string::npos) return "";
        const auto end = dep.location.find('/', slash + 1);
        if (end == std::string::npos) return "";
        return lowered(dep.location.substr(prefix.size(), slash - prefix.size()) + "." +
                       dep.location.substr(slash + 1, end - slash - 1));
    }
    // Downloaded files must still match the manifest's hash; each folder is hashed once per run.
    bool verified(const fs::path& dir, const std::string& integrity) {
        const std::string key = dir.string() + "|" + integrity;
        if (verified_.count(key)) return true;
        std::string actual, error;
        if (!treeIntegrity(dir, actual, error) || actual != integrity) return false;
        verified_.insert(key);
        return true;
    }
    std::shared_ptr<PackageIndex> packages_;
    std::unordered_set<std::string> verified_;
};

// Std names are reserved: "std", "std.x", "std/x", "standard/1/x.os". They never reach a local file or a dependency.
bool isStdReserved(const std::string& name) {
    const size_t sep = name.find_first_of("./\\");
    const std::string first = name.substr(0, sep);
    if (first == "std") return true;
    return first == "standard" && sep != std::string::npos && name[sep] != '.';
}

// "./x", "../x", ".\x", absolute and drive-letter paths: always a file, never a dependency.
bool isPathShaped(const std::string& name) {
    if (startsWith(name, "./") || startsWith(name, ".\\") || startsWith(name, "../") || startsWith(name, "..\\")) return true;
    if (name.size() >= 2 && std::isalpha(static_cast<unsigned char>(name[0])) && name[1] == ':') return true;
    return fs::path(name).has_root_path();
}

// "json2/parser.os" -> "json2.parser": the dotted name the package and dependency sources understand.
std::string logicalName(std::string name) {
    name = stripOsExtension(name);
    std::replace(name.begin(), name.end(), '/', '.');
    std::replace(name.begin(), name.end(), '\\', '.');
    return name;
}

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

// A source file is one module, however it was reached ("pkg.a.mod" and "pkg.a" are both src/a/mod.os; a path
// import and a package import can name the same file). The first identity given to a file is kept for it.
struct FileIdentities {
    std::mutex mu;
    std::unordered_map<std::string, std::pair<ModuleId, std::string>> known;   // file -> id, package root
};
FileIdentities& fileIdentities() {
    static FileIdentities instance;
    return instance;
}

void unifyFileIdentity(ResolvedModule& m) {
    if (m.id.package == "std") return;   // unifyStdIdentity covers these
    std::error_code ec;
    std::string key = fs::weakly_canonical(fs::path(m.displayPath), ec).generic_string();
#ifdef _WIN32
    key = toLower(key);
#endif
    FileIdentities& ids = fileIdentities();
    std::lock_guard<std::mutex> lock(ids.mu);
    const auto [it, inserted] = ids.known.emplace(key, std::make_pair(m.id, m.packageRoot));
    if (inserted) return;
    m.id = it->second.first;
    if (m.packageRoot.empty()) m.packageRoot = it->second.second;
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

PackageIndex::Owner PackageIndex::ownerOf(const std::string& importerFile) {
    Owner owner;
    std::lock_guard<std::mutex> lock(mutex_);
    if (!importerFile.empty()) {
        std::error_code ec;
        const std::string dir = fs::absolute(fs::path(importerFile), ec).parent_path().lexically_normal().string();
        auto it = above_.find(dir);
        if (it == above_.end()) {
            std::string error;
            auto manifest = findManifest(dir, error);
            it = above_.emplace(dir, std::move(manifest)).first;
            if (!error.empty()) aboveError_[dir] = error;
        }
        if (it->second) {
            owner.manifest = &*it->second;
            owner.owns = true;
            return owner;
        }
        const auto err = aboveError_.find(dir);
        if (err != aboveError_.end()) owner.error = err->second;
    }
    if (root_) owner.manifest = &*root_;
    return owner;
}

const PackageManifest* PackageIndex::manifestIn(const std::string& dir) {
    std::lock_guard<std::mutex> lock(mutex_);
    std::error_code ec;
    const std::string key = fs::absolute(fs::path(dir), ec).lexically_normal().string();
    auto it = exact_.find(key);
    if (it == exact_.end()) {
        std::string error;
        it = exact_.emplace(key, readManifestInDir(key, error)).first;
    }
    return it->second ? &*it->second : nullptr;
}

ModuleResolver::ModuleResolver(std::string toolchainRoot,
                               std::optional<PackageManifest> manifest,
                               std::optional<Lockfile> lock) {
    (void)lock;   // P1: dependency integrity checks
    {   // a new resolver starts with no file known
        std::lock_guard<std::mutex> guard(fileIdentities().mu);
        fileIdentities().known.clear();
    }
    const std::string edition = manifest ? manifest->edition : "1";
    packages_ = std::make_shared<PackageIndex>(std::move(manifest));
    std_ = std::make_unique<StdSource>(std::move(toolchainRoot), edition);
    path_ = std::make_unique<PathSource>(packages_);
    package_ = std::make_unique<PackageSource>(packages_);
    dependency_ = std::make_unique<DependencySource>(packages_);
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

bool ModuleResolver::claimPackage(ResolvedModule& m, std::string& error) {
    if (m.packageRoot.empty() || m.id.package == "std" || m.id.package == "path") return true;
    auto downloaded = [](const std::string& root) {
        return fs::path(root).generic_string().find("/.omni/packages/") != std::string::npos;
    };
    const std::string version = m.id.version;
    std::string key = m.id.package + "@" + version;
    auto inserted = packageRoots_.emplace(key, m.packageRoot);
    std::error_code ec;
    // Two downloaded packages may share a name and version (different authors): number the later ones.
    for (int n = 2; !inserted.second; ++n) {
        if (fs::equivalent(inserted.first->second, m.packageRoot, ec) || (ec && inserted.first->second == m.packageRoot)) return true;
        if (!downloaded(inserted.first->second) || !downloaded(m.packageRoot)) break;
        m.id.version = version + "+" + std::to_string(n);
        key = m.id.package + "@" + m.id.version;
        inserted = packageRoots_.emplace(key, m.packageRoot);
    }
    if (inserted.second) return true;
    error = "Two different packages are both '" + key + "':\n  " + inserted.first->second + "\n  " + m.packageRoot +
            "\nTo resolve this: give one of them a different name or version in its omni.json.";
    return false;
}

ResolveResult ModuleResolver::resolve(const ModuleRequest& req) {
    ResolveResult result;
    const bool quoted = req.quoted || req.isPath;
    std::optional<ResolvedModule> found;

    auto attempt = [&](ModuleSource& src, const ModuleRequest& r) {
        result.tried.push_back("[" + src.describe() + "]");
        return src.resolve(r, result.tried);
    };

    if (isStdReserved(req.name)) {
        found = attempt(*std_, req);
    } else if (quoted && isPathShaped(req.name)) {
        found = attempt(*path_, req);
    } else if (!quoted) {
        found = attempt(*package_, req);
        if (!found) found = attempt(*dependency_, req);
    } else {
        // Bare quoted name: the package / a dependency first, then a local file; both matching is an error.
        ModuleRequest lib = req;
        lib.name = logicalName(req.name);
        lib.isPath = lib.quoted = false;
        auto fromLib = attempt(*package_, lib);
        if (!fromLib) fromLib = attempt(*dependency_, lib);
        if (!fromLib) {
            found = attempt(*path_, req);
        } else {
            std::vector<std::string> scratch;
            auto fromFile = path_->resolve(req, scratch);
            std::error_code ec;
            if (fromFile && !fs::equivalent(fromFile->displayPath, fromLib->displayPath, ec)) {
                result.error = "Import \"" + req.name + "\" is ambiguous: it matches the package module '" +
                               fromLib->id.toString() + "' (" + fromLib->displayPath + ") and the local file " +
                               fromFile->displayPath + ".\nTo resolve this: write \"./" + req.name +
                               (fs::path(req.name).extension().empty() ? ".os" : "") +
                               "\" for the file, or rename one of them.";
            } else {
                found = std::move(fromLib);
            }
        }
    }

    if (found) {
        unifyStdIdentity(*found);
        if (claimPackage(*found, result.error)) {
            unifyFileIdentity(*found);
            recordWatchDependency(found->displayPath);
            result.module = std::move(found);
        }
    }
    if (!result.module && result.error.empty()) result.error = "Module '" + req.name + "' not found.";
    return result;
}

bool ModuleResolver::beginLoad(const ModuleId& id) { return loading_.insert(id.toString()).second; }
void ModuleResolver::endLoad(const ModuleId& id) { loading_.erase(id.toString()); }

} // namespace Omniscript