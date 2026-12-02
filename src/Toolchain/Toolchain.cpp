// src/Toolchain/Toolchain.cpp
#include <omniscript/Toolchain/Toolchain.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cctype>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <set>
#include <sstream>
#include <system_error>
#include <thread>

namespace Omniscript::Toolchain {

namespace fs = std::filesystem;

namespace {

#ifdef _WIN32
constexpr const char* kExe = ".exe";
constexpr const char* kScript = ".bat";
constexpr char kPathSep = ';';
#else
constexpr const char* kExe = "";
constexpr const char* kScript = "";
constexpr char kPathSep = ':';
#endif

std::string env(const char* name) {
    const char* v = std::getenv(name);
    return v ? std::string(v) : std::string();
}

bool isDir(const Path& p) { std::error_code ec; return !p.empty() && fs::is_directory(p, ec); }
bool isFile(const Path& p) { std::error_code ec; return !p.empty() && fs::is_regular_file(p, ec); }

// No trailing separator: a trailing backslash before a closing quote escapes the quote in Java's
// command-line parsing, which is how sdkmanager.bat hands its arguments over.
std::string plain(const Path& p) {
    std::string s = p.string();
    while (s.size() > 1 && (s.back() == '/' || s.back() == '\\')) s.pop_back();
    return s;
}

std::vector<std::string> subdirNames(const Path& dir) {
    std::vector<std::string> out;
    std::error_code ec;
    if (!isDir(dir)) return out;
    for (fs::directory_iterator it(dir, ec), end; !ec && it != end; it.increment(ec)) {
        std::error_code e2;
        if (it->is_directory(e2)) out.push_back(it->path().filename().string());
    }
    return out;
}

// --- versions --------------------------------------------------------------------------------

struct Version {
    std::vector<long> parts;
    bool pre = false;      // "-rc1", "-beta2", ...
};

Version parseVersion(const std::string& s) {
    Version v;
    long cur = 0;
    bool have = false;
    for (char c : s) {
        if (std::isdigit(static_cast<unsigned char>(c))) {
            cur = cur * 10 + (c - '0');
            have = true;
        } else if (c == '.') {
            if (have) v.parts.push_back(cur);
            cur = 0;
            have = false;
        } else {
            if (have) v.parts.push_back(cur);
            have = false;
            v.pre = true;
            break;
        }
    }
    if (have) v.parts.push_back(cur);
    return v;
}

bool versionBefore(const Version& a, const Version& b) {
    const size_t n = std::max(a.parts.size(), b.parts.size());
    for (size_t i = 0; i < n; ++i) {
        const long x = i < a.parts.size() ? a.parts[i] : 0;
        const long y = i < b.parts.size() ? b.parts[i] : 0;
        if (x != y) return x < y;
    }
    return a.pre && !b.pre;
}

// Names sorted best-first (highest version, stable releases before pre-releases of the same number).
std::vector<std::string> bestFirst(std::vector<std::string> names) {
    std::stable_sort(names.begin(), names.end(), [](const std::string& a, const std::string& b) {
        return versionBefore(parseVersion(b), parseVersion(a));
    });
    return names;
}

// --- SHA-256 ---------------------------------------------------------------------------------

class Sha256 {
public:
    void update(const uint8_t* data, size_t len) {
        total_ += len;
        while (len > 0) {
            const size_t take = std::min(len, buf_.size() - bufLen_);
            std::memcpy(buf_.data() + bufLen_, data, take);
            bufLen_ += take; data += take; len -= take;
            if (bufLen_ == buf_.size()) { block(buf_.data()); bufLen_ = 0; }
        }
    }
    std::string finish() {
        const uint64_t bits = total_ * 8;
        const uint8_t pad = 0x80;
        update(&pad, 1);
        const uint8_t zero = 0;
        while (bufLen_ != 56) update(&zero, 1);
        uint8_t len[8];
        for (int i = 0; i < 8; ++i) len[i] = static_cast<uint8_t>(bits >> (56 - 8 * i));
        update(len, 8);
        std::ostringstream os;
        for (uint32_t w : h_) os << std::hex << std::setw(8) << std::setfill('0') << w;
        return os.str();
    }

private:
    static uint32_t rotr(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }
    void block(const uint8_t* p) {
        static const uint32_t K[64] = {
            0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
            0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
            0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
            0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
            0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
            0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
            0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
            0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2};
        uint32_t w[64];
        for (int i = 0; i < 16; ++i)
            w[i] = (uint32_t(p[4*i]) << 24) | (uint32_t(p[4*i+1]) << 16) | (uint32_t(p[4*i+2]) << 8) | p[4*i+3];
        for (int i = 16; i < 64; ++i) {
            const uint32_t s0 = rotr(w[i-15], 7) ^ rotr(w[i-15], 18) ^ (w[i-15] >> 3);
            const uint32_t s1 = rotr(w[i-2], 17) ^ rotr(w[i-2], 19) ^ (w[i-2] >> 10);
            w[i] = w[i-16] + s0 + w[i-7] + s1;
        }
        uint32_t a = h_[0], b = h_[1], c = h_[2], d = h_[3], e = h_[4], f = h_[5], g = h_[6], hh = h_[7];
        for (int i = 0; i < 64; ++i) {
            const uint32_t S1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
            const uint32_t ch = (e & f) ^ (~e & g);
            const uint32_t t1 = hh + S1 + ch + K[i] + w[i];
            const uint32_t S0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
            const uint32_t mj = (a & b) ^ (a & c) ^ (b & c);
            const uint32_t t2 = S0 + mj;
            hh = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
        }
        h_[0] += a; h_[1] += b; h_[2] += c; h_[3] += d; h_[4] += e; h_[5] += f; h_[6] += g; h_[7] += hh;
    }

    std::array<uint32_t, 8> h_{0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19};
    std::array<uint8_t, 64> buf_{};
    size_t bufLen_ = 0;
    uint64_t total_ = 0;
};

// --- processes -------------------------------------------------------------------------------

// Runs argv through the shell, every argument quoted. Output goes straight to the terminal so the
// user sees download and install progress.
int run(const std::vector<std::string>& argv, const Path& stdinFile, std::ostream& out) {
    std::string cmd;
    for (size_t i = 0; i < argv.size(); ++i) {
        if (i) cmd += ' ';
        cmd += "\"" + argv[i] + "\"";
    }
    if (!stdinFile.empty()) cmd += " < \"" + stdinFile.string() + "\"";
    out << "> " << cmd << std::endl;
#ifdef _WIN32
    cmd = "\"" + cmd + "\"";   // cmd.exe /c strips one outer quote pair
#endif
    return std::system(cmd.c_str());
}

void setEnv(const char* name, const std::string& value) {
#ifdef _WIN32
    _putenv_s(name, value.c_str());
#else
    setenv(name, value.c_str(), 1);
#endif
}

// --- locating --------------------------------------------------------------------------------

struct Root { Path path; std::string origin; };

std::vector<Root> sdkRoots(const Locations& loc) {
    std::vector<Root> roots;
    std::set<std::string> seen;
    auto add = [&](const Path& p, const char* origin) {
        if (!isDir(p)) return;
        std::error_code ec;
        const std::string key = fs::weakly_canonical(p, ec).string();
        if (!seen.insert(key).second) return;
        roots.push_back({p, origin});
    };
    add(loc.explicitSdk, "--android-sdk");
    if (!loc.bundledDir.empty()) add(loc.bundledDir / "android" / "sdk", "bundled");
    if (const auto v = env("ANDROID_HOME"); !v.empty()) add(v, "ANDROID_HOME");
    if (const auto v = env("ANDROID_SDK_ROOT"); !v.empty()) add(v, "ANDROID_SDK_ROOT");
#ifdef _WIN32
    if (const auto v = env("LOCALAPPDATA"); !v.empty()) add(Path(v) / "Omniscript" / "android-sdk", "short path");
    if (const auto v = env("LOCALAPPDATA"); !v.empty()) add(Path(v) / "Android" / "Sdk", "default location");
#elif defined(__APPLE__)
    if (const auto v = env("HOME"); !v.empty()) add(Path(v) / "Library" / "Android" / "sdk", "default location");
#else
    if (const auto v = env("HOME"); !v.empty()) add(Path(v) / "Android" / "Sdk", "default location");
#endif
    return roots;
}

bool validNdk(const Path& root) {
    return isDir(root / "toolchains" / "llvm" / "prebuilt" / hostNdkTag() / "bin");
}

std::string ndkVersion(const Path& root) {
    std::ifstream in(root / "source.properties");
    std::string line;
    while (std::getline(in, line)) {
        if (line.rfind("Pkg.Revision", 0) != 0) continue;
        const size_t eq = line.find('=');
        if (eq == std::string::npos) continue;
        std::string v = line.substr(eq + 1);
        v.erase(0, v.find_first_not_of(" \t"));
        v.erase(v.find_last_not_of(" \t\r\n") + 1);
        if (!v.empty()) return v;
    }
    return root.filename().string();
}

void findNdk(const Locations& loc, const std::vector<Root>& roots, AndroidToolchain& tc) {
    const int minMajor = androidPins().minNdkMajor;
    auto accept = [&](const Path& root, const std::string& origin) {
        if (!validNdk(root)) return false;
        const std::string ver = ndkVersion(root);
        const Version v = parseVersion(ver);
        if (!v.parts.empty() && v.parts[0] < minMajor) {
            tc.notes.push_back("ignored NDK " + ver + " at " + plain(root) + " (older than r" + std::to_string(minMajor) + ")");
            return false;
        }
        tc.ndk = {root, ver, origin};
        return true;
    };
    auto fromSdkRoot = [&](const Path& sdk, const std::string& origin) {
        for (const auto& name : bestFirst(subdirNames(sdk / "ndk")))
            if (accept(sdk / "ndk" / name, origin)) return true;
        return accept(sdk / "ndk-bundle", origin);
    };

    if (!loc.explicitNdk.empty()) {
        if (accept(loc.explicitNdk, "--toolchain") || fromSdkRoot(loc.explicitNdk, "--toolchain")) return;
        tc.notes.push_back("--toolchain " + plain(loc.explicitNdk) + " is not an Android NDK");
    }
    for (const char* var : {"ANDROID_NDK_HOME", "ANDROID_NDK_ROOT", "NDK_HOME"}) {
        const std::string v = env(var);
        if (!v.empty() && accept(v, var)) return;
    }
    for (const auto& r : roots)
        if (fromSdkRoot(r.path, r.origin)) return;
}

bool validBuildTools(const Path& dir) {
    return isFile(dir / (std::string("aapt2") + kExe)) && isFile(dir / "lib" / "apksigner.jar");
}

void findBuildTools(const std::vector<Root>& roots, AndroidToolchain& tc) {
    for (const auto& r : roots) {
        for (const auto& name : bestFirst(subdirNames(r.path / "build-tools"))) {
            const Path dir = r.path / "build-tools" / name;
            if (validBuildTools(dir)) { tc.buildTools = {dir, name, r.origin}; return; }
        }
    }
}

void findPlatform(const std::vector<Root>& roots, AndroidToolchain& tc) {
    const int minApi = androidPins().minApi;
    for (const auto& r : roots) {
        std::vector<std::string> versions;
        for (const auto& name : subdirNames(r.path / "platforms"))
            if (name.rfind("android-", 0) == 0 && name.size() > 8 && std::isdigit(static_cast<unsigned char>(name[8])))
                versions.push_back(name.substr(8));
        for (const auto& ver : bestFirst(versions)) {
            const Version v = parseVersion(ver);
            if (v.parts.empty() || v.parts[0] < minApi) continue;
            const Path jar = r.path / "platforms" / ("android-" + ver) / "android.jar";
            if (isFile(jar)) { tc.platform = {jar, ver, r.origin}; return; }
        }
    }
}

int javaMajor(const Path& home) {
    std::ifstream in(home / "release");
    std::string line;
    while (std::getline(in, line)) {
        if (line.rfind("JAVA_VERSION=", 0) != 0) continue;
        std::string v = line.substr(13);
        v.erase(std::remove(v.begin(), v.end(), '"'), v.end());
        v.erase(std::remove(v.begin(), v.end(), '\r'), v.end());
        const Version ver = parseVersion(v);
        if (ver.parts.empty()) return 0;
        return (ver.parts[0] == 1 && ver.parts.size() > 1) ? int(ver.parts[1]) : int(ver.parts[0]);   // "1.8.0" -> 8
    }
    return 0;   // unknown
}

void findJava(const Locations& loc, AndroidToolchain& tc) {
    const int minMajor = androidPins().minJavaMajor;
    const std::string javaName = std::string("java") + kExe;
    // `home` is the JDK folder (it holds bin/ and the `release` file); it may not exist for a stub on PATH.
    auto acceptExe = [&](const Path& exe, const Path& home, const std::string& origin) {
        if (!isFile(exe)) return false;
        const int major = javaMajor(home);
        if (major != 0 && major < minMajor) {
            tc.notes.push_back("ignored JDK " + std::to_string(major) + " at " + plain(home) + " (need " + std::to_string(minMajor) + "+)");
            return false;
        }
        tc.java = {exe, major ? std::to_string(major) : std::string(), origin};
        return true;
    };
    auto accept = [&](const Path& home, const std::string& origin) {
        return acceptExe(home / "bin" / javaName, home, origin);
    };

    if (const auto v = env("JAVA_HOME"); !v.empty() && accept(v, "JAVA_HOME")) return;
    if (!loc.bundledDir.empty()) {
        const Path jdk = loc.bundledDir / "jdk";
        if (accept(jdk, "bundled")) return;
        for (const auto& name : bestFirst(subdirNames(jdk)))
            if (accept(jdk / name, "bundled")) return;
    }
    std::stringstream path(env("PATH"));
    std::string dir;
    while (std::getline(path, dir, kPathSep)) {
        if (dir.empty()) continue;
        if (acceptExe(Path(dir) / javaName, Path(dir).parent_path(), "PATH")) return;
    }
}

void findCmdlineTools(const std::vector<Root>& roots, AndroidToolchain& tc) {
    const std::string name = std::string("sdkmanager") + kScript;
    for (const auto& r : roots) {
        const Path latest = r.path / "cmdline-tools" / "latest" / "bin" / name;
        // source.properties sits in every complete install; a half-extracted one lacks it.
        if (isFile(latest) && isFile(latest.parent_path().parent_path() / "source.properties")) { tc.cmdlineTools = {latest, "latest", r.origin}; return; }
        for (const auto& v : bestFirst(subdirNames(r.path / "cmdline-tools"))) {
            const Path p = r.path / "cmdline-tools" / v / "bin" / name;
            if (isFile(p) && isFile(p.parent_path().parent_path() / "source.properties")) { tc.cmdlineTools = {p, v, r.origin}; return; }
        }
    }
}

void findPlatformTools(const std::vector<Root>& roots, AndroidToolchain& tc) {
    const std::string name = std::string("adb") + kExe;
    for (const auto& r : roots) {
        const Path p = r.path / "platform-tools" / name;
        if (isFile(p)) { tc.platformTools = {p, "", r.origin}; return; }
    }
}

// --- downloading -----------------------------------------------------------------------------

struct CmdlineArchive {
    const char* file;
    const char* sha256;
};

// Google's "command line tools only" package, build 15859902. The SHA-256 values come from
// Google's download page; a mismatch aborts the install.
CmdlineArchive cmdlineArchive() {
#ifdef _WIN32
    return {"commandlinetools-win-15859902_latest.zip", "90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a"};
#elif defined(__APPLE__)
#  if defined(__aarch64__)
    return {"commandlinetools-mac_arm64-15859902_latest.zip", "835b62a26162b229b441d1f6d4680383815a270809eb33522c0d480fa5002c4e"};
#  else
    return {"commandlinetools-mac_x86_64-15859902_latest.zip", "c5a6378ab5cf7e0d5701921405115befff13e9ff7417fb588389338f8bd050f3"};
#  endif
#else
    return {"commandlinetools-linux-15859902_latest.zip", "4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583"};
#endif
}

bool download(const std::string& url, const Path& dest, std::ostream& out) {
    return run({"curl", "-L", "--fail", "--retry", "3", "--connect-timeout", "20", "-o", plain(dest), url}, {}, out) == 0;
}

bool extractZip(const Path& zip, const Path& dest, std::ostream& out) {
    std::error_code ec;
    fs::create_directories(dest, ec);
#ifdef _WIN32
    if (run({"tar", "-xf", plain(zip), "-C", plain(dest)}, {}, out) == 0) return true;   // bsdtar ships with Windows 10+
    return run({"powershell", "-NoProfile", "-Command",
                "Expand-Archive -LiteralPath '" + plain(zip) + "' -DestinationPath '" + plain(dest) + "' -Force"}, {}, out) == 0;
#else
    if (run({"unzip", "-q", "-o", plain(zip), "-d", plain(dest)}, {}, out) == 0) return true;
    return run({"tar", "-xf", plain(zip), "-C", plain(dest)}, {}, out) == 0;
#endif
}

// Windows refuses to rename a directory while anything (Defender, the search indexer, a
// just-finished extractor) still holds a handle on a file inside it, which shows up as
// "Permission denied". Retry with a short back-off, then fall back to copy + delete.
// On failure `ec` is left set.
bool moveDirectory(const Path& from, const Path& to, std::ostream& out, std::error_code& ec) {
    for (int attempt = 0; attempt < 12; ++attempt) {
        ec.clear();
        fs::rename(from, to, ec);
        if (!ec) return true;
        if (attempt == 0) out << "Waiting for another program to release the files (antivirus scan?)...\n";
        std::this_thread::sleep_for(std::chrono::milliseconds(250 * (attempt + 1)));
    }
    out << "Renaming still blocked (" << ec.message() << "); copying instead...\n";
    std::error_code cleanup;
    fs::remove_all(to, cleanup);
    ec.clear();
    if (!fs::exists(from)) {
        out << "Source folder is missing: " << plain(from) << "\n";
        ec = std::make_error_code(std::errc::no_such_file_or_directory);
        return false;
    }
    fs::create_directories(to.parent_path(), cleanup);
    fs::copy(from, to, fs::copy_options::recursive | fs::copy_options::copy_symlinks, ec);
    if (ec) {
        out << "Copy failed: " << ec.message() << " (from " << plain(from) << " to " << plain(to) << ")\n";
        return false;
    }
    fs::remove_all(from, cleanup);   // best effort; the work folder is deleted afterwards anyway
    return true;
}

// Number of files in a zip according to `tar -tf`, or -1 when it cannot be listed.
long countZipFiles(const Path& zip, const Path& listFile) {
    std::string cmd = "tar -tf \"" + zip.string() + "\" > \"" + listFile.string() + "\"";
#ifdef _WIN32
    cmd = "\"" + cmd + "\"";
#endif
    if (std::system(cmd.c_str()) != 0) return -1;
    std::ifstream f(listFile);
    std::string line;
    long n = 0;
    while (std::getline(f, line)) {
        while (!line.empty() && (line.back() == '\r' || line.back() == ' ')) line.pop_back();
        if (!line.empty() && line.back() != '/') ++n;
    }
    std::error_code ec;
    fs::remove(listFile, ec);
    return n;
}

long countFiles(const Path& dir) {
    long n = 0;
    std::error_code ec;
    for (fs::recursive_directory_iterator it(dir, fs::directory_options::skip_permission_denied, ec), end; !ec && it != end; it.increment(ec)) {
        std::error_code e2;
        if (it->is_regular_file(e2)) ++n;
    }
    return n;
}

bool installCmdlineTools(const Path& sdkRoot, std::ostream& out) {
    const CmdlineArchive a = cmdlineArchive();
    const Path work = sdkRoot / ".omniscript-download";
    const Path zip = work / a.file;
    const Path extracted = work / "extracted";
    std::error_code ec;
    fs::create_directories(work, ec);

    std::string err;
    std::string have = isFile(zip) ? sha256File(zip, err) : std::string();
    if (have != a.sha256) {
        fs::remove(zip, ec);
        out << "Downloading Android command-line tools (about 150 MB)...\n";
        const std::string url = std::string("https://dl.google.com/android/repository/") + a.file;
        if (!download(url, zip, out)) {
            out << "\nDownload failed. You can fetch\n  " << url << "\nyourself and save it as\n  " << plain(zip)
                << "\nthen run the command again.\n";
            return false;
        }
        have = sha256File(zip, err);
        if (have != a.sha256) {
            out << "\nChecksum mismatch for " << a.file << "\n  expected " << a.sha256 << "\n  got      " << have
                << "\nThe file was removed. If Google has published a new build, update cmdlineArchive() in Toolchain.cpp.\n";
            fs::remove(zip, ec);
            return false;
        }
    }
    // The archive holds one top-level folder, "cmdline-tools"; sdkmanager insists on <root>/cmdline-tools/<version>/.
    const Path dest = sdkRoot / "cmdline-tools" / "latest";
#ifdef _WIN32
    // Extract straight into place, dropping the top-level folder, so nothing has to be renamed while
    // antivirus still has the freshly written files open.
    {
        fs::remove_all(dest, ec);
        fs::create_directories(dest, ec);
        const int rc = run({"tar", "-xf", plain(zip), "-C", plain(dest), "--strip-components=1"}, {}, out);
        const long expected = countZipFiles(zip, work / ".list.txt");
        const long got = countFiles(dest);
        if (rc == 0 && expected > 0 && got == expected && isFile(dest / "source.properties")) {
            fs::remove_all(work, ec);
            return true;
        }
        if (rc == 0 && expected > 0 && got != expected) {
            out << "Extraction was incomplete: " << got << " of " << expected << " files were written to " << plain(dest)
                << ".\nThe path is probably too long for Windows. Set OMNISCRIPT_TOOLCHAIN_DIR to a short folder (for example C:\\osdk) and run again.\n";
            fs::remove_all(dest, ec);
            return false;
        }
        out << "Direct extraction did not work; trying the slower method...\n";
        fs::remove_all(dest, ec);
    }
#endif
    fs::remove_all(extracted, ec);
    if (!extractZip(zip, extracted, out)) {
        out << "\nCould not extract " << plain(zip) << "\n";
        return false;
    }
    fs::remove_all(dest, ec);
    fs::create_directories(dest.parent_path(), ec);
    moveDirectory(extracted / "cmdline-tools", dest, out, ec);
    if (ec) {
        out << "Could not move the command-line tools into place: " << ec.message() << "\n";
        return false;
    }
    fs::remove_all(work, ec);
    return true;
}

// --- JDK (Eclipse Temurin) -------------------------------------------------------------------

// Value of the first string field `key` found after position `from` in a JSON text. Enough for
// reading two fields out of Adoptium's response; not a general JSON parser.
std::string jsonString(const std::string& s, size_t from, const std::string& key) {
    const std::string k = "\"" + key + "\"";
    size_t p = s.find(k, from);
    if (p == std::string::npos) return {};
    p = s.find(':', p + k.size());
    if (p == std::string::npos) return {};
    ++p;
    while (p < s.size() && std::isspace(static_cast<unsigned char>(s[p]))) ++p;
    if (p >= s.size() || s[p] != '"') return {};
    const size_t e = s.find('"', p + 1);
    if (e == std::string::npos) return {};
    return s.substr(p + 1, e - p - 1);
}

bool endsWith(const std::string& s, const std::string& suffix) {
    return s.size() >= suffix.size() && s.compare(s.size() - suffix.size(), suffix.size(), suffix) == 0;
}

bool isHex64(const std::string& s) {
    if (s.size() != 64) return false;
    return std::all_of(s.begin(), s.end(), [](char c) { return std::isxdigit(static_cast<unsigned char>(c)) != 0; });
}

struct JdkAsset { std::string url; std::string sha256; };

// Asks Adoptium for the latest Temurin JDK package for this machine and reads its download link and
// SHA-256 from the answer.
bool findJdkAsset(const Path& work, std::ostream& out, JdkAsset& asset) {
#ifdef _WIN32
    const char* os = "windows";
#elif defined(__APPLE__)
    const char* os = "mac";
#else
    const char* os = "linux";
#endif
#if defined(__aarch64__) || defined(_M_ARM64)
    const char* arch = "aarch64";
#else
    const char* arch = "x64";
#endif
    const std::string api = "https://api.adoptium.net/v3/assets/latest/" + std::to_string(androidPins().jdkMajor) +
        "/hotspot?architecture=" + arch + "&image_type=jdk&os=" + os + "&vendor=eclipse";
    const Path json = work / "jdk-release.json";
    std::error_code ec;
    fs::remove(json, ec);
    if (!download(api, json, out)) return false;
    std::ifstream in(json, std::ios::binary);
    std::stringstream ss;
    ss << in.rdbuf();
    const std::string text = ss.str();
    const size_t pkg = text.find("\"package\"");
    if (pkg == std::string::npos) return false;
    asset.sha256 = jsonString(text, pkg, "checksum");
    asset.url = jsonString(text, pkg, "link");
    for (auto& c : asset.sha256) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    const bool archiveOk = endsWith(asset.url, ".zip") || endsWith(asset.url, ".tar.gz");
    return isHex64(asset.sha256) && asset.url.rfind("https://", 0) == 0 && archiveOk;
}

bool extractArchive(const Path& file, const Path& dest, std::ostream& out) {
    if (file.extension() == ".zip") return extractZip(file, dest, out);
    std::error_code ec;
    fs::create_directories(dest, ec);
    return run({"tar", "-xzf", plain(file), "-C", plain(dest)}, {}, out) == 0;
}

// Downloads Temurin into <bundledDir>/jdk (no admin rights, no PATH change). findJava() looks there.
bool installJdk(const Path& bundledDir, std::ostream& out) {
    const Path work = bundledDir / ".omniscript-download-jdk";
    std::error_code ec;
    fs::create_directories(work, ec);
    if (ec) {
        out << "Cannot create " << plain(work) << ": " << ec.message() << "\n";
        return false;
    }

    const std::string manual = "\nOr install a JDK yourself (for example: winget install EclipseAdoptium.Temurin.21.JDK) and run the command again.\n";
    out << "Looking up the latest Eclipse Temurin JDK " << androidPins().jdkMajor << "...\n";
    JdkAsset asset;
    if (!findJdkAsset(work, out, asset)) {
        out << "\nCould not find a JDK download from api.adoptium.net." << manual;
        return false;
    }

    const std::string fileName = asset.url.substr(asset.url.rfind('/') + 1);
    const Path archive = work / fileName;
    std::string err;
    std::string have = isFile(archive) ? sha256File(archive, err) : std::string();
    if (have != asset.sha256) {
        fs::remove(archive, ec);
        out << "Downloading " << fileName << " (about 200 MB)...\n";
        if (!download(asset.url, archive, out)) {
            out << "\nDownload failed." << manual;
            return false;
        }
        have = sha256File(archive, err);
        if (have != asset.sha256) {
            out << "\nChecksum mismatch for " << fileName << "\n  expected " << asset.sha256 << "\n  got      " << have
                << "\nThe file was removed.\n";
            fs::remove(archive, ec);
            return false;
        }
    }

    const Path extracted = work / "extracted";
    fs::remove_all(extracted, ec);
    if (!extractArchive(archive, extracted, out)) {
        out << "\nCould not extract " << plain(archive) << "\n";
        return false;
    }
    const auto tops = subdirNames(extracted);
    if (tops.size() != 1) {
        out << "\nUnexpected JDK archive layout (expected one top-level folder).\n";
        return false;
    }
    Path home = extracted / tops[0];
    if (isDir(home / "Contents" / "Home")) home = home / "Contents" / "Home";   // macOS layout

    const Path dest = bundledDir / "jdk";
    fs::remove_all(dest, ec);
    fs::create_directories(dest.parent_path(), ec);
    moveDirectory(home, dest, out, ec);
    if (ec) {
        out << "Could not move the JDK into " << plain(dest) << ": " << ec.message() << "\n";
        return false;
    }
    fs::remove_all(work, ec);
    return true;
}

std::string pad(const std::string& s, size_t n) { return s.size() >= n ? s + " " : s + std::string(n - s.size(), ' '); }

} // namespace

// ---------------------------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------------------------

const char* abiDirName(AndroidAbi abi) {
    switch (abi) {
        case AndroidAbi::Arm64: return "arm64-v8a";
        case AndroidAbi::Arm32: return "armeabi-v7a";
        case AndroidAbi::X86_64: return "x86_64";
        case AndroidAbi::X86_32: return "x86";
    }
    return "arm64-v8a";
}

const char* abiTriple(AndroidAbi abi) {
    switch (abi) {
        case AndroidAbi::Arm64: return "aarch64-linux-android";
        case AndroidAbi::Arm32: return "armv7a-linux-androideabi";
        case AndroidAbi::X86_64: return "x86_64-linux-android";
        case AndroidAbi::X86_32: return "i686-linux-android";
    }
    return "aarch64-linux-android";
}

std::string hostNdkTag() {
#ifdef _WIN32
    return "windows-x86_64";
#elif defined(__APPLE__)
    return "darwin-x86_64";    // the NDK ships one universal toolchain folder for both Mac architectures
#else
    return "linux-x86_64";
#endif
}

const AndroidPins& androidPins() {
    static const AndroidPins pins;
    return pins;
}

bool versionLess(const std::string& a, const std::string& b) { return versionBefore(parseVersion(a), parseVersion(b)); }

std::string sha256File(const Path& file, std::string& error) {
    error.clear();
    std::ifstream in(file, std::ios::binary);
    if (!in) { error = "cannot open " + file.string(); return {}; }
    Sha256 h;
    std::array<char, 1 << 16> buf;
    while (in) {
        in.read(buf.data(), static_cast<std::streamsize>(buf.size()));
        const auto n = static_cast<size_t>(in.gcount());
        if (n) h.update(reinterpret_cast<const uint8_t*>(buf.data()), n);
    }
    if (in.bad()) { error = "read error on " + file.string(); return {}; }
    return h.finish();
}

Path defaultBundledDir(const Path& engineRoot, const Path& exeDir) {
    if (const auto v = env("OMNISCRIPT_TOOLCHAIN_DIR"); !v.empty()) return v;
    if (!engineRoot.empty()) {
        const Path dev = engineRoot / "dependencies" / "toolchain";
        if (isDir(dev)) return dev;
    }
    if (!exeDir.empty()) {
        const Path installed = exeDir / "toolchain";
        if (isDir(installed)) return installed;
    }
    // Nothing exists yet: this is where --setup will create it.
    if (!engineRoot.empty()) return engineRoot / "dependencies" / "toolchain";
    return exeDir / "toolchain";
}

Path AndroidToolchain::aapt2() const { return buildTools.path / (std::string("aapt2") + kExe); }
Path AndroidToolchain::apksignerJar() const { return buildTools.path / "lib" / "apksigner.jar"; }
Path AndroidToolchain::keytool() const { return java.path.parent_path() / (std::string("keytool") + kExe); }
Path AndroidToolchain::ndkBin() const { return ndk.path / "toolchains" / "llvm" / "prebuilt" / hostNdkTag() / "bin"; }
Path AndroidToolchain::ndkSysroot() const { return ndk.path / "toolchains" / "llvm" / "prebuilt" / hostNdkTag() / "sysroot"; }
Path AndroidToolchain::nativeAppGlueDir() const { return ndk.path / "sources" / "android" / "native_app_glue"; }

Path AndroidToolchain::ndkClang(AndroidAbi abi, int api) const {
#ifdef _WIN32
    const char* suffix = "-clang.cmd";
#else
    const char* suffix = "-clang";
#endif
    return ndkBin() / (std::string(abiTriple(abi)) + std::to_string(api) + suffix);
}

std::vector<std::string> AndroidToolchain::missing() const {
    std::vector<std::string> m;
    if (!ndk.found()) m.push_back("Android NDK (r" + std::to_string(androidPins().minNdkMajor) + " or newer)");
    if (!buildTools.found()) m.push_back("Android build-tools (aapt2, apksigner)");
    if (!platform.found()) m.push_back("Android platform (android.jar, API " + std::to_string(androidPins().minApi) + "+)");
    if (!java.found()) m.push_back("JDK " + std::to_string(androidPins().minJavaMajor) + " or newer");
    return m;
}

AndroidToolchain locateAndroid(const Locations& loc) {
    AndroidToolchain tc;
    const std::vector<Root> roots = sdkRoots(loc);
    findNdk(loc, roots, tc);
    findBuildTools(roots, tc);
    findPlatform(roots, tc);
    findJava(loc, tc);
    findCmdlineTools(roots, tc);
    findPlatformTools(roots, tc);
    return tc;
}

std::string describeAndroid(const AndroidToolchain& tc) {
    std::ostringstream os;
    auto row = [&](const char* label, const Component& c, const char* absent) {
        os << "  " << pad(label, 14);
        if (c.found())
            os << pad(c.version.empty() ? "-" : c.version, 16) << plain(c.path) << "  (" << c.origin << ")\n";
        else
            os << absent << "\n";
    };
    os << "Android toolchain:\n";
    row("NDK", tc.ndk, "MISSING");
    row("build-tools", tc.buildTools, "MISSING");
    row("platform", tc.platform, "MISSING");
    row("JDK", tc.java, "MISSING");
    row("sdkmanager", tc.cmdlineTools, "not found (only needed to install)");
    row("adb", tc.platformTools, "not found (only needed to install/run on a device)");
    for (const auto& n : tc.notes) os << "  note: " << n << "\n";
    return os.str();
}

int setupAndroid(const Locations& loc, const SetupOptions& opt, std::ostream& out, std::istream& in) {
    AndroidToolchain tc = locateAndroid(loc);
    out << describeAndroid(tc);

    if (opt.statusOnly) return tc.ready() ? 0 : 1;
    const bool needAdb = !tc.platformTools.found();
    if (tc.ready() && !needAdb) {
        out << "\nThe Android toolchain is ready.\n";
        return 0;
    }

    const bool needJdk = !tc.java.found();
    if (needJdk && loc.bundledDir.empty()) {
        out << "\nA JDK " << androidPins().minJavaMajor << "+ is required (apksigner and sdkmanager are Java programs).\n"
            << "Install one (for example: winget install EclipseAdoptium.Temurin.21.JDK), set JAVA_HOME or put it on PATH,\n"
            << "then run this command again.\n";
        return 2;
    }

    Locations where = loc;
    Path sdkRoot = opt.installRoot;
    if (sdkRoot.empty()) {
        if (loc.bundledDir.empty()) {
            out << "\nNo install location: pass an install root or a bundled toolchain folder.\n";
            return 4;
        }
        sdkRoot = loc.bundledDir / "android" / "sdk";
#ifdef _WIN32
        // The SDK has deeply nested folders; past ~260 characters Windows tools silently drop files.
        if (plain(sdkRoot).size() > 80) {
            if (const auto v = env("LOCALAPPDATA"); !v.empty()) {
                sdkRoot = Path(v) / "Omniscript" / "android-sdk";
                out << "Note: the engine folder path is long, so the Android SDK goes into " << plain(sdkRoot)
                    << " (Windows limits paths to 260 characters).\n";
                where.explicitSdk = sdkRoot;
            }
        }
#endif
    } else {
        where.explicitSdk = sdkRoot;
    }

    std::vector<std::string> packages;
    if (!tc.ndk.found()) packages.push_back("ndk;" + androidPins().ndk);
    if (!tc.buildTools.found()) packages.push_back("build-tools;" + androidPins().buildTools);
    if (!tc.platform.found()) packages.push_back("platforms;" + androidPins().platform);
    if (needAdb) packages.push_back("platform-tools");

    out << "\nWill install:\n";
    if (needJdk)
        out << "  JDK " << androidPins().jdkMajor << " (Eclipse Temurin, about 200 MB) into " << plain(loc.bundledDir / "jdk") << "\n";
    for (const auto& p : packages) out << "  " << p << "  (into " << plain(sdkRoot) << ")\n";
    if (!packages.empty())
        out << "Android packages are about 1 GB in total. Components you already have elsewhere are reused, not copied.\n";

    if (!opt.acceptLicenses) {
        out << "\n";
        if (!packages.empty())
            out << "The Android packages are Google software under the Android Software Development Kit License Agreement:\n"
                << "  https://developer.android.com/studio/terms\n";
        if (needJdk)
            out << "Eclipse Temurin is open source (GPLv2 with Classpath Exception): https://adoptium.net/about/\n";
        out << "Download and install the above? [y/N] " << std::flush;
        std::string answer;
        std::getline(in, answer);
        for (auto& c : answer) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
        if (answer != "y" && answer != "yes") {
            out << "Cancelled; nothing was installed. (Use --accept-licenses to skip this question.)\n";
            return 3;
        }
    }

    std::error_code ec;
    if (needJdk) {
        if (!installJdk(loc.bundledDir, out)) return 2;
        tc.java = locateAndroid(where).java;
        if (!tc.java.found()) {
            out << "The JDK was installed but could not be used from " << plain(loc.bundledDir / "jdk") << ".\n";
            return 2;
        }
        out << "JDK " << tc.java.version << " ready at " << plain(tc.java.path) << "\n\n";
    }

    if (packages.empty()) {
        AndroidToolchain done = locateAndroid(where);
        out << describeAndroid(done);
        if (!done.ready()) return 5;
        out << "\nDone. Build for Android with:\n  osengine game.os --make --target android\n";
        return 0;
    }

    fs::create_directories(sdkRoot, ec);
    if (ec) {
        out << "Cannot create " << plain(sdkRoot) << ": " << ec.message() << "\n";
        return 4;
    }

    Path sdkmanager = tc.cmdlineTools.path;
    if (sdkmanager.empty()) {
        if (!installCmdlineTools(sdkRoot, out)) return 4;
        AndroidToolchain after = locateAndroid(where);
        sdkmanager = after.cmdlineTools.path;
        if (sdkmanager.empty()) {
            out << "The command-line tools were installed but sdkmanager was not found under "
                << plain(sdkRoot / "cmdline-tools") << ".\n";
            return 4;
        }
    }

    // sdkmanager (a Java program) finds its JVM through JAVA_HOME.
    setEnv("JAVA_HOME", plain(tc.java.path.parent_path().parent_path()));

    const Path yes = sdkRoot / ".omniscript-yes.txt";
    {
        std::ofstream f(yes, std::ios::binary);
        for (int i = 0; i < 64; ++i) f << "y\n";
    }
    const std::string root = "--sdk_root=" + plain(sdkRoot);
    int rc = run({plain(sdkmanager), root, "--licenses"}, yes, out);
    fs::remove(yes, ec);
    if (rc != 0) {
        out << "\nsdkmanager could not accept the licenses (exit code " << rc << ").\n";
        return 5;
    }

    std::vector<std::string> cmd{plain(sdkmanager), root};
    cmd.insert(cmd.end(), packages.begin(), packages.end());
    rc = run(cmd, {}, out);
    if (rc != 0) {
        out << "\nsdkmanager failed (exit code " << rc << "). Run the same command again to resume; finished packages are kept.\n";
        return 5;
    }

    AndroidToolchain final = locateAndroid(where);
    out << "\n" << describeAndroid(final);
    if (!final.ready()) {
        out << "\nStill missing:\n";
        for (const auto& m : final.missing()) out << "  " << m << "\n";
        return 5;
    }
    out << "\nDone. Build for Android with:\n  osengine game.os --make --target android\n";
    return 0;
}

} // namespace Omniscript::Toolchain