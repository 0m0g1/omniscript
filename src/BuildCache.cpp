// src/BuildCache.cpp
#include <omniscript/Driver/BuildCache.h>
#include <omniscript/Modules/Sha256.h>

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <psapi.h>
#elif defined(__linux__)
#include <dlfcn.h>
#include <link.h>
#endif

#include <chrono>
#include <algorithm>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <sstream>

namespace fs = std::filesystem;

namespace Omniscript {
namespace {

constexpr const char* kFormat = "oscache-4";

bool readAll(const fs::path& p, std::string& out) {
    std::ifstream in(p, std::ios::binary);
    if (!in) return false;
    std::ostringstream ss;
    ss << in.rdbuf();
    out = ss.str();
    return true;
}

// Write to a temp file, then rename, so a reader never sees a half-written file.
bool writeAtomic(const fs::path& p, const std::string& data) {
    const fs::path tmp = p.string() + ".tmp" +
        std::to_string(std::chrono::steady_clock::now().time_since_epoch().count());
    std::error_code ec;
    {
        std::ofstream out(tmp, std::ios::binary | std::ios::trunc);
        out.write(data.data(), static_cast<std::streamsize>(data.size()));
        out.close();
        if (!out) { fs::remove(tmp, ec); return false; }
    }
    fs::rename(tmp, p, ec);
    if (ec) { std::error_code ignored; fs::remove(tmp, ignored); return false; }
    return true;
}

std::string absolutePath(const std::string& path) {
    std::error_code ec;
    const fs::path abs = fs::absolute(path, ec);
    return ec ? path : abs.lexically_normal().string();
}

std::string treeHash(const std::string& dir) {
    std::set<std::string> files;
    std::error_code ec;
    fs::recursive_directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec), end;
    for (; !ec && it != end; it.increment(ec)) {
        std::error_code fec;
        if (it->is_regular_file(fec)) files.insert(it->path().generic_string());
    }
    std::string all;
    for (const auto& f : files) all += f + "\n";
    return sha256Hex(all);
}

// Full paths (UTF-8) of the shared libraries currently loaded in this process.
std::vector<std::string> loadedLibraries() {
    std::vector<std::string> out;
#ifdef _WIN32
    std::vector<HMODULE> modules(1024);
    DWORD needed = 0;
    if (!EnumProcessModules(GetCurrentProcess(), modules.data(),
                            static_cast<DWORD>(modules.size() * sizeof(HMODULE)), &needed)) return out;
    modules.resize(std::min<size_t>(modules.size(), needed / sizeof(HMODULE)));
    for (HMODULE m : modules) {
        wchar_t buf[32768];
        const DWORD n = GetModuleFileNameW(m, buf, 32768);
        if (n == 0 || n >= 32768) continue;
        const auto u8 = fs::path(std::wstring(buf, n)).u8string();
        out.emplace_back(u8.begin(), u8.end());
    }
#elif defined(__linux__)
    dl_iterate_phdr([](dl_phdr_info* info, size_t, void* data) {
        if (info->dlpi_name && info->dlpi_name[0] == '/')
            static_cast<std::vector<std::string>*>(data)->emplace_back(info->dlpi_name);
        return 0;
    }, &out);
#endif
    return out;
}

bool loadLibrary(const std::string& path) {
#ifdef _WIN32
    const fs::path p(std::u8string(path.begin(), path.end()));
    // Altered search path: the library's own dependencies are looked up next to it.
    return LoadLibraryExW(p.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH) != nullptr;
#elif defined(__linux__)
    return dlopen(path.c_str(), RTLD_NOW | RTLD_GLOBAL) != nullptr;
#else
    (void)path;
    return false;
#endif
}

fs::path userCacheDir() {
    auto env = [](const char* name) -> fs::path {
        const char* v = std::getenv(name);
        return v && *v ? fs::path(v) : fs::path();
    };
#ifdef _WIN32
    if (auto p = env("LOCALAPPDATA"); !p.empty()) return p / "omniscript" / "cache";
#else
    if (auto p = env("XDG_CACHE_HOME"); !p.empty()) return p / "omniscript";
    if (auto p = env("HOME"); !p.empty()) return p / ".cache" / "omniscript";
#endif
    std::error_code ec;
    return fs::temp_directory_path(ec) / "omniscript-cache";
}

} // namespace

std::string BuildCache::directoryFor(const std::string& entryFile, const std::string& custom) {
    if (!custom.empty()) return custom;
    std::error_code ec;
    fs::path dir = entryFile.empty() ? fs::current_path(ec)
                                     : fs::absolute(entryFile, ec).lexically_normal().parent_path();
    while (!dir.empty()) {
        if (fs::is_regular_file(dir / "omni.json", ec)) return (dir / ".oscache").string();
        const fs::path parent = dir.parent_path();
        if (parent == dir) break;
        dir = parent;
    }
    return userCacheDir().string();
}

size_t BuildCache::clear(const std::string& cacheDir) {
    std::error_code ec;
    std::vector<fs::path> entries;
    for (fs::directory_iterator it(cacheDir, ec), end; !ec && it != end; it.increment(ec)) {
        const std::string name = it->path().filename().string();
        // Only our own entry folders: --cache-dir may point somewhere with other files.
        if (name.size() == 64 && name.find_first_not_of("0123456789abcdef") == std::string::npos &&
            fs::exists(it->path() / "manifest", ec))
            entries.push_back(it->path());
    }
    size_t removed = 0;
    for (const auto& e : entries) {
        std::error_code rec;
        fs::remove_all(e, rec);
        if (!rec) ++removed;
    }
    return removed;
}

BuildCache& BuildCache::global() {
    static BuildCache cache;
    return cache;
}

void BuildCache::begin(const std::string& cacheDir, const std::vector<std::string>& settings,
                       const std::string& compilerStamp) {
    std::lock_guard<std::mutex> lock(mutex_);
    deps_.clear();
    missing_.clear();
    trees_.clear();
    stamp_ = sha256Hex(compilerStamp);
    const auto libs = loadedLibraries();
    startLibs_ = {libs.begin(), libs.end()};
    std::string key = kFormat;
    for (const auto& s : settings) key += std::to_string(s.size()) + ":" + s;
    dir_ = (fs::path(cacheDir) / sha256Hex(key)).string();
}

bool BuildCache::active() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return !dir_.empty();
}

void BuildCache::reset() {
    std::lock_guard<std::mutex> lock(mutex_);
    dir_.clear();
    deps_.clear();
    missing_.clear();
    trees_.clear();
}

void BuildCache::recordMissing(const std::string& path) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (!dir_.empty()) missing_.insert(absolutePath(path));
}

void BuildCache::recordTree(const std::string& dir) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (dir_.empty()) return;
    const std::string abs = absolutePath(dir);
    trees_.emplace(abs, treeHash(abs));
}

void BuildCache::record(const std::string& path) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (dir_.empty()) return;
    std::string content;
    if (!readAll(path, content)) return;
    std::error_code ec;
    const fs::path abs = fs::absolute(path, ec);
    // First read wins: it is what an edit during compilation must be compared against.
    deps_.emplace(ec ? path : abs.lexically_normal().string(), sha256Hex(content));
}

// manifest: format, compiler stamp, object hash, entry, then "<sha256> <path>" per dependency.
std::optional<CachedBuild> BuildCache::load(bool loadLibs) const {
    std::lock_guard<std::mutex> lock(mutex_);
    if (dir_.empty()) return std::nullopt;

    std::ifstream in(fs::path(dir_) / "manifest", std::ios::binary);
    std::string format, stamp, objectHash, line;
    CachedBuild build;
    if (!in || !std::getline(in, format) || format != kFormat ||
        !std::getline(in, stamp) || stamp != stamp_ ||
        !std::getline(in, objectHash) || !std::getline(in, build.entry)) return std::nullopt;

    size_t count = 0;
    std::vector<std::string> libs;
    while (std::getline(in, line)) {
        if (line.rfind("lib ", 0) == 0) { libs.push_back(line.substr(4)); continue; }
        if (line.rfind("missing ", 0) == 0) {
            std::error_code ec;
            if (fs::is_regular_file(line.substr(8), ec)) return std::nullopt;
            continue;
        }
        if (line.rfind("tree ", 0) == 0) {
            if (line.size() < 71 || treeHash(line.substr(70)) != line.substr(5, 64)) return std::nullopt;
            continue;
        }
        if (line.size() < 66) return std::nullopt;
        std::string content;
        if (!readAll(line.substr(65), content) || sha256Hex(content) != line.substr(0, 64))
            return std::nullopt;
        ++count;
    }
    if (count == 0) return std::nullopt;

    if (!readAll(fs::path(dir_) / "program.o", build.object) ||
        sha256Hex(build.object) != objectHash) return std::nullopt;

    // Only once everything else matched: load what the compile had loaded.
    if (loadLibs) for (const auto& lib : libs)
        if (!loadLibrary(lib)) return std::nullopt;
    return build;
}

void BuildCache::store(const CachedBuild& build) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (dir_.empty() || deps_.empty()) return;
    std::error_code ec;
    fs::create_directories(dir_, ec);
    if (ec) return;

    std::string manifest = std::string(kFormat) + "\n" + stamp_ + "\n" + sha256Hex(build.object) + "\n" + build.entry + "\n";
    for (const auto& [path, hash] : deps_) manifest += hash + " " + path + "\n";
    for (const auto& path : missing_) manifest += "missing " + path + "\n";
    for (const auto& [path, hash] : trees_) manifest += "tree " + hash + " " + path + "\n";
    for (const auto& lib : loadedLibraries())
        if (!startLibs_.count(lib)) manifest += "lib " + lib + "\n";

    if (writeAtomic(fs::path(dir_) / "program.o", build.object))
        writeAtomic(fs::path(dir_) / "manifest", manifest);
}

} // namespace Omniscript
