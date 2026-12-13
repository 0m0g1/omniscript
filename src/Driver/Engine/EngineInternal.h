// EngineInternal.h
// Shared includes and file-local helpers for the Engine.cpp split.
// Private to these files: include it only from the .cpp files next to it.
#pragma once
// src/Engine.cpp
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#else
#include <unistd.h>
#include <signal.h>
#include <sys/wait.h>
#endif
#include <omniscript/Driver/Engine.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Diagnostics/FixSuggestions.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Tooling/DocGen.h>
#include <omniscript/Tooling/Formatter.h>
#include <omniscript/Modules/PkgCli.h>
#include <omniscript/Driver/BuildCache.h>
#include <omniscript/Modules/Sha256.h>
#include <omniscript/Modules/ModuleResolver.h>
#include <omniscript/Toolchain/Toolchain.h>
#include <omniscript/Modules/PackageManifest.h>
#include <omniscript/Core/utils.h>
#include <llvm/Support/FileSystem.h>
#include <llvm/TargetParser/Host.h>
#include <omniscript/extern/ExternResolver.h>
#include <omniscript/Statements/ExternHeaderBlock.h>
#include <filesystem>
#include <iostream>
#include <fstream>
#include <sstream>
#include <thread>
#include <chrono>
#include <algorithm>
#include <thread>
#include <atomic>
#include <chrono>
#include <ctime>
#include <cstdlib>
#include <cctype>
#include <vector>
#include <string_view>

namespace Omniscript {

namespace fs = std::filesystem;

namespace {

// Checks the file a --doc* option was pointed at and explains what is wrong in plain words.
// Returns "" when the file can be read. `given` is what the user typed, `resolved` what it maps to.
std::string pathProblem(const std::string& option, const std::string& given, const std::string& resolved) {
    std::error_code ec;
    const fs::path p(resolved);
    std::string shown = "'" + resolved + "'";
    if (given != resolved) shown += " (from '" + given + "')";

    if (!fs::exists(p, ec)) {
        std::string msg = option + ": cannot open " + shown + " - file not found.";
        if (!resolved.empty() && (resolved[0] == '/' || resolved[0] == '\\')) {
            if (fs::exists(fs::path("." + resolved), ec)) {
                msg += "\n  Did you mean '." + resolved + "'? A leading '/' means the root of the drive, not this folder.";
            } else {
                msg += "\n  A leading '/' means the root of the drive. Use a relative path such as ./folder/file.os instead.";
            }
        } else {
            msg += "\n  Paths are relative to the folder you run from (" + fs::current_path(ec).string() + ").";
        }
        return msg;
    }
    if (fs::is_directory(p, ec)) {
        return option + ": " + shown + " is a folder, but a source file (like std.os) is needed.";
    }
    std::ifstream probe(resolved, std::ios::binary);
    if (!probe) return option + ": cannot read " + shown + " - permission denied or the file is locked.";
    return "";
}

// Number of single-character edits between two strings (for "did you mean" suggestions).
size_t editDistance(const std::string& a, const std::string& b) {
    std::vector<size_t> prev(b.size() + 1), cur(b.size() + 1);
    for (size_t j = 0; j <= b.size(); ++j) prev[j] = j;
    for (size_t i = 1; i <= a.size(); ++i) {
        cur[0] = i;
        for (size_t j = 1; j <= b.size(); ++j) {
            const size_t sub = prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1);
            cur[j] = std::min({prev[j] + 1, cur[j - 1] + 1, sub});
        }
        std::swap(prev, cur);
    }
    return prev[b.size()];
}

// The known option closest to what was typed, or "" if nothing is close.
std::string closestOption(const std::string& arg, const std::vector<std::string>& options) {
    std::string best;
    size_t bestDistance = arg.size();
    const size_t limit = std::max<size_t>(1, std::min<size_t>(3, arg.size() / 3));
    for (const auto& o : options) {
        if (arg.size() >= 4 && o.rfind(arg, 0) == 0) return o;              // "--doc-s" -> "--doc-search"
        const size_t d = editDistance(arg, o);
        if (d < bestDistance) { bestDistance = d; best = o; }
    }
    return bestDistance <= limit ? best : std::string();
}

// Set by --no-cache. Kept apart from config.incremental, whose validation needs other settings.
} // namespace
extern bool g_noCache;                                // defined in EngineOptionTables.cpp
namespace {

// "" unless --cache-dir was given.
std::string customCacheDir(const Config& config) {
    const std::string dir = std::filesystem::path(config.cacheDirectory).string();
    return dir == std::filesystem::path(Config{}.cacheDirectory).string() ? std::string() : dir;
}

// What an option expects as its value, for error messages.
std::string optionHint(const std::string& o) {
    if (o == "--target" || o == "--target-os") return "one of: linux, windows, macos, freebsd, android, ios, wasm, uefi";
    if (o == "--target-arch") return "one of: x86_64, arm64, x86_32, arm32, riscv64, wasm32, wasm64";
    if (o == "-O" || o == "--optimization-level") return "a number from 0 to 3, e.g. -O 2";
    if (o == "--heap-size" || o == "--stack-size") return "a size such as 64MB, 512K or 2GB";
    if (o == "--parallel-jobs") return "a whole number, e.g. --parallel-jobs 4";
    if (o == "--max-errors") return "a whole number, e.g. --max-errors 20";
    if (o == "--gc") return "one of: none, refcounting, marksweep, generational, incremental";
    if (o == "--safety") return "one of: unsafe, minimal, standard, paranoid";
    if (o == "--main-source" || o == "--source") return "a source file path";
    if (o == "--enable-modules" || o == "--cache-dir") return "a folder path";
    if (o == "--error-log") return "a file path for the log";
    if (o == "--toolchain") return "a folder path (for android: the NDK root)";
    if (o == "--setup") return "android or linux";
    if (o == "--target-triple") return "a target triple such as x86_64-pc-windows-msvc";
    if (o == "--profiler") return "a profiler type such as perf (optionally followed by an output path)";
    return "";
}

bool hasFlag(int argc, char* argv[], const char* flag) {
    for (int j = 1; j < argc; ++j) if (std::string_view(argv[j]) == flag) return true;
    return false;
}

std::string describeOptionError(const std::string& option, const std::string& value, bool hasValue, bool missing) {
    const std::string hint = optionHint(option);
    std::string msg = (missing || !hasValue) ? option + " needs a value" : "Invalid value '" + value + "' for " + option;
    if (!hint.empty()) msg += ": expected " + hint;
    return msg + ".";
}


// ---------------------------------------------------------------- --debug log file
// --debug writes the compiler/runtime debug lines to a file, one per run, and says where. Nothing is overwritten or deleted.
//   folder: --log-dir <dir>  >  OMNISCRIPT_LOG_DIR  >  <working folder>/.omniscript/logs
//   name:   <entry>.<yyyymmdd-hhmmss>.debug.log (errors go to the sibling <entry>.<stamp>.errors.log)
//   --log-file <path> sets the exact file, --debug-console keeps the debug lines on the terminal.
// Only the Debug build emits debug lines; a Release build says so instead of leaving an empty file.
} // namespace
struct DebugLogOptions {
    std::string dir;
    std::string file;
    bool toConsole = false;
};
extern DebugLogOptions g_debugLog;                    // defined in EngineOptionTables.cpp
namespace {

void printDebugLogLine(const std::string& text) {
    // Plain, colour-free and stable ("[debug] log: <absolute path>") so tools can pick the path out of the output.
    std::ostream& out = console.isDiagJson() ? std::cerr : std::cout;
    out << "[debug] " << text << std::endl;
}

void finishDebugLog() {
    const std::string path = console.debugLogPath();
    if (path.empty()) return;
    const size_t lines = console.closeDebugLog();
    printDebugLogLine("log: " + path + " (" + std::to_string(lines) + " lines)");
}

void startDebugLog(const std::string& sourceFile) {
    if (!console.isDebugging() || g_debugLog.toConsole || !console.debugLogPath().empty()) return;
#ifndef DEBUG
    printDebugLogLine("this engine build has no debug logging (use the Debug build); --debug has no effect here");
    return;
#else
    std::error_code ec;
    fs::path file;
    bool defaultDir = false;
    fs::path dir;
    if (!g_debugLog.file.empty()) {
        file = g_debugLog.file;
    } else {
        dir = g_debugLog.dir;
        if (dir.empty()) {
            if (const char* d = std::getenv("OMNISCRIPT_LOG_DIR"); d && *d) dir = d;
        }
        if (dir.empty()) {
            dir = fs::current_path(ec) / ".omniscript" / "logs";
            defaultDir = true;
        }
        std::string base = (sourceFile.empty() || sourceFile == "-") ? "session" : fs::path(sourceFile).stem().string();
        for (char& ch : base) if (!(std::isalnum(static_cast<unsigned char>(ch)) || ch == '.' || ch == '-' || ch == '_')) ch = '_';
        const std::time_t now = std::time(nullptr);
        std::tm tmv{};
#ifdef _WIN32
        localtime_s(&tmv, &now);
#else
        localtime_r(&now, &tmv);
#endif
        char stamp[32];
        std::strftime(stamp, sizeof stamp, "%Y%m%d-%H%M%S", &tmv);
        file = dir / (base + "." + stamp + ".debug.log");
    }
    if (file.has_parent_path()) fs::create_directories(file.parent_path(), ec);
    if (!dir.empty()) {
        // Keep logs out of the repo: a `.gitignore` containing `*` in .omniscript (default) or in the chosen folder.
        const fs::path gi = (defaultDir ? dir.parent_path() : dir) / ".gitignore";
        if (!fs::exists(gi, ec)) { std::ofstream g(gi); if (g) g << "*\n"; }
    }
    const fs::path abs = fs::absolute(file, ec).lexically_normal();
    std::string err;
    if (!console.openDebugLog(abs.string(), err)) {
        printDebugLogLine("could not open " + abs.string() + " (" + err + "); debug lines stay on the terminal");
        return;
    }
    std::string errPath = abs.string();
    const std::string suffix = ".debug.log";
    if (errPath.size() > suffix.size() && errPath.compare(errPath.size() - suffix.size(), suffix.size(), suffix) == 0)
        errPath.replace(errPath.size() - suffix.size(), suffix.size(), ".errors.log");
    else errPath += ".errors.log";
    console.setErrorLogPath(errPath);
    printDebugLogLine("log: " + abs.string());
    std::atexit(finishDebugLog);   // registered after the Console singleton exists, so it runs before the Console is destroyed
#endif
}

} // namespace

constexpr uint64_t Engine::ArgumentParser::hash(std::string_view str) noexcept {
    uint64_t hash = 14695981039346656037ULL;
    for (char c : str) {
        hash ^= static_cast<uint64_t>(c);
        hash *= 1099511628211ULL;
    }
    return hash;
}

namespace {

// `osengine --setup <android|linux> [--status] [--accept-licenses] [--android-sdk <dir>] [--toolchain <dir>]`
// Looks for (and installs what is missing of) the external tools a non-host target needs, then the
// caller exits with the returned code. `i` is the index of "--setup" on entry and of the last
// consumed token on return. Returns -1 and sets `error` for a usage mistake.
int runSetupCommand(int argc, char* argv[], int& i, const Config& config, std::string& error) {
    namespace tc = Toolchain;
    if (i + 1 >= argc) {
        error = "--setup needs a target: osengine --setup android  (or: --setup linux)";
        return -1;
    }
    const std::string what = argv[++i];

    tc::SetupOptions options;
    tc::Locations loc;
    loc.explicitNdk = config.toolchainPath;   // --toolchain given before --setup
    for (int j = i + 1; j < argc; ++j) {
        const std::string_view a = argv[j];
        if (a == "--status") options.statusOnly = true;
        else if (a == "--accept-licenses") options.acceptLicenses = true;
        else if (a == "--android-sdk" || a == "--toolchain") {
            if (j + 1 >= argc) { error = std::string(a) + " needs a folder path."; return -1; }
            (a == "--android-sdk" ? loc.explicitSdk : loc.explicitNdk) = argv[++j];
        } else {
            error = "Unknown option '" + std::string(a) + "' after --setup. Valid: --status, --accept-licenses, --android-sdk <dir>, --toolchain <dir>.";
            return -1;
        }
        i = j;
    }

    static int anchor = 0;
    const fs::path exeDir = fs::path(llvm::sys::fs::getMainExecutable(nullptr, &anchor)).parent_path();
    loc.bundledDir = tc::defaultBundledDir(toolchainRoot(), exeDir);

    if (what == "android") return tc::setupAndroid(loc, options, std::cout, std::cin);
    if (what == "linux") {
        std::cout << "--setup linux is not implemented yet (it will download the Zig cross-linker).\n";
        return 1;
    }
    error = "--setup: unknown target '" + what + "'. Use: android or linux.";
    return -1;
}

// std platform folders for a target (most specific first); see setStdPlatforms().
std::vector<std::string> stdPlatformsFor(TargetOS os) {
    switch (os) {
        case TargetOS::Windows: return {"windows", "desktop"};
        case TargetOS::Linux:   return {"linux", "desktop"};
        case TargetOS::MacOS:   return {"macos", "desktop"};
        case TargetOS::Android: return {"android"};
        default:                return {};
    }
}

// Points the module system at this build: std platform overlay for the target, and the package
// manifest (omni.json) found by walking up from the entry file's folder. Returns "" or an error
// for a manifest that exists but is broken.
std::string configureModules(const Config& config) {
    setStdPlatforms(stdPlatformsFor(config.resolveTargetOS()));

    const std::string entry = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
    std::string startDir;
    if (!entry.empty() && entry != "-") {
        std::error_code ec;
        const fs::path abs = fs::absolute(fs::path(entry), ec);
        startDir = (ec ? fs::path(entry) : abs).parent_path().string();
    }
    std::string error;
    auto manifest = findManifest(startDir, error);   // empty startDir = cwd
    if (!manifest && !error.empty()) return error;
    ModuleResolver::configureGlobal(toolchainRoot().string(), std::move(manifest), std::nullopt);
    return "";
}

} // namespace

namespace {
struct SourceStamp {
    fs::file_time_type time{};
    std::uintmax_t size = 0;
    bool operator==(const SourceStamp&) const = default;   // size too: FAT/network mounts have coarse mtimes
};
using StampMap = std::unordered_map<std::string, SourceStamp>;

StampMap snapshotSources(const Config& config, const std::vector<std::string>& extra = {}) {
    StampMap stamps;
    auto add = [&](const std::string& p) {
        if (p.empty() || p == "-") return;
        std::error_code ec;
        auto t = fs::last_write_time(p, ec);
        if (ec) return;   // mid-save (delete + rename); it shows up as a change once it is back
        auto sz = fs::file_size(p, ec);
        stamps[p] = SourceStamp{t, ec ? 0 : sz};
    };
    if (config.sourcePaths.empty()) add(config.filePath);
    else for (const auto& s : config.sourcePaths) add(s);
    for (const auto& p : extra) add(p);   // imported files found by ModuleResolver
    return stamps;
}

// Blocks until a watched file differs from `before`. Returns false if `stop` was raised.
bool waitForChange(const Config& config, const StampMap& before, const std::atomic<bool>& stop) {
    using namespace std::chrono;
    const auto interval = config.hotReload.pollInterval;
    const auto slice = std::min<milliseconds>(interval, milliseconds(100));   // keeps Ctrl-C responsive
    auto next = steady_clock::now() + interval;
    while (!stop.load(std::memory_order_acquire)) {
        std::this_thread::sleep_for(slice);
        if (steady_clock::now() < next) continue;
        next += interval;
        if (snapshotSources(config) != before) return true;
    }
    return false;
}
} // namespace

namespace {
// One child process at a time. Windows: job object (kill-on-close) so no orphan keeps the port open.
class ChildProcess {
public:
    ChildProcess() = default;
    ChildProcess(const ChildProcess&) = delete;
    ChildProcess& operator=(const ChildProcess&) = delete;
    ~ChildProcess() {
        terminate();
#ifdef _WIN32
        if (job_) CloseHandle(job_);
#endif
    }

    bool start(const std::string& exe, const std::vector<std::string>& args) {
#ifdef _WIN32
        if (!job_) {
            job_ = CreateJobObjectA(nullptr, nullptr);
            if (job_) {
                JOBOBJECT_EXTENDED_LIMIT_INFORMATION info{};
                info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
                SetInformationJobObject(job_, JobObjectExtendedLimitInformation, &info, sizeof(info));
            }
        }
        std::string cmd = quote(exe);
        for (const auto& a : args) cmd += " " + quote(a);
        STARTUPINFOA si{};
        si.cb = sizeof(si);
        PROCESS_INFORMATION pi{};
        if (!CreateProcessA(nullptr, cmd.data(), nullptr, nullptr, TRUE, CREATE_SUSPENDED,
                            nullptr, nullptr, &si, &pi)) return false;
        if (job_) AssignProcessToJobObject(job_, pi.hProcess);
        ResumeThread(pi.hThread);
        CloseHandle(pi.hThread);
        proc_ = pi.hProcess;
        return true;
#else
        pid_ = fork();
        if (pid_ == 0) {
            std::vector<char*> argv;
            argv.push_back(const_cast<char*>(exe.c_str()));
            for (const auto& a : args) argv.push_back(const_cast<char*>(a.c_str()));
            argv.push_back(nullptr);
            execv(exe.c_str(), argv.data());
            _exit(127);
        }
        return pid_ > 0;
#endif
    }

    // True exactly once, when the child has ended on its own.
    bool exited(int& code) {
#ifdef _WIN32
        if (!proc_) return false;
        if (WaitForSingleObject(proc_, 0) != WAIT_OBJECT_0) return false;
        DWORD c = 0;
        GetExitCodeProcess(proc_, &c);
        code = static_cast<int>(c);
        CloseHandle(proc_);
        proc_ = nullptr;
        return true;
#else
        if (pid_ <= 0) return false;
        int st = 0;
        if (waitpid(pid_, &st, WNOHANG) != pid_) return false;
        code = WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
        pid_ = -1;
        return true;
#endif
    }

    // Kill and wait until it is really gone (the new instance needs the port).
    void terminate() {
#ifdef _WIN32
        if (!proc_) return;
        TerminateProcess(proc_, 1);
        WaitForSingleObject(proc_, 5000);
        CloseHandle(proc_);
        proc_ = nullptr;
#else
        if (pid_ <= 0) return;
        ::kill(pid_, SIGTERM);
        for (int i = 0; i < 40; ++i) {
            if (waitpid(pid_, nullptr, WNOHANG) == pid_) { pid_ = -1; return; }
            usleep(50000);
        }
        ::kill(pid_, SIGKILL);
        waitpid(pid_, nullptr, 0);
        pid_ = -1;
#endif
    }

private:
#ifdef _WIN32
    static std::string quote(const std::string& s) {
        std::string out = "\"";
        for (char c : s) { if (c == '"') out += '\\'; out += c; }
        return out + "\"";
    }
    HANDLE proc_ = nullptr;
    HANDLE job_ = nullptr;
#else
    pid_t pid_ = -1;
#endif
};

std::string currentExecutable(const Config& config) {
#ifdef _WIN32
    char buf[MAX_PATH] = {};
    if (GetModuleFileNameA(nullptr, buf, MAX_PATH) > 0) return buf;
#else
    char buf[4096] = {};
    ssize_t n = readlink("/proc/self/exe", buf, sizeof(buf) - 1);
    if (n > 0) return std::string(buf, static_cast<size_t>(n));
#endif
    return config.rawArgs.empty() ? std::string("omniscript") : config.rawArgs[0];
}
} // namespace

namespace {
// Changes whenever the compiler binary is rebuilt.
std::string compilerStamp() {
    std::error_code ec;
    static int anchor = 0;
    const std::string exe = llvm::sys::fs::getMainExecutable(nullptr, &anchor);
    return exe + "|" + std::to_string(std::filesystem::file_size(exe, ec)) + "|" +
           std::to_string(std::filesystem::last_write_time(exe, ec).time_since_epoch().count());
}

// Everything else, besides file contents, that changes the generated code.
std::vector<std::string> cacheSettings(const Config& config) {
    namespace sfs = std::filesystem;
    std::error_code ec;
    std::vector<std::string> s{
        sfs::current_path(ec).string(),
        toolchainRoot().string(),
        llvm::sys::getHostCPUName().str(),
        config.getTargetSummary(),
        config.filePath,
        config.mainSourceFile,
        config.entry,
        std::to_string(config.uefi),
        config.languageStandard,
        std::to_string(config.optimization.level),
        std::to_string(config.optimization.enableTailCallOptimization),
        std::to_string(static_cast<int>(config.runtime.safetyLevel)),
        std::to_string(config.runtime.enableParallelGC),
        std::to_string(config.runtime.gcThreads),
        std::to_string(config.security.enableControlFlowIntegrity),
        std::to_string(config.security.enableAddressSanitizer),
        std::to_string(config.security.enablePositionIndependentCode),
        std::to_string(config.diagnostics.debugMode),
        std::to_string(config.debugInfo),                      // a -g object has debug info, a plain one does not
        std::to_string(static_cast<int>(config.mode)),
        latestEdition(toolchainRoot()),                        // a new std edition => rebuild
        config.cpuFeatures,
    };
    if (config.mode == CompileMode::AOT) {
        s.push_back(std::filesystem::path(config.outputPath).string());
        s.push_back(std::filesystem::path(config.toolchainPath).string());
        s.push_back(std::to_string(static_cast<int>(config.aot.outputFormat)));
        s.push_back(std::to_string(config.aot.staticLinking));
        s.push_back(std::to_string(config.aot.generateDebugInfo));
        s.push_back(std::string(config.aot.linkerPath.begin(), config.aot.linkerPath.end()));
        for (const auto& v : config.aot.linkerFlags) s.push_back("flag " + std::string(v));
        for (const auto& v : config.aot.libraries) s.push_back("lib " + std::string(v));
        for (const auto& v : config.aot.libraryPaths) s.push_back("libpath " + std::string(v));
    }
    for (const auto& path : config.sourcePaths) s.push_back(path);
    return s;
}
// The file an AOT build writes (matches the naming in LLVMAOTBackend::emitToFile).
std::filesystem::path aotOutputFile(const Config& config) {
    std::filesystem::path p(config.outputPath);
#ifdef _WIN32
    if (config.aot.outputFormat == OutputFormat::Executable && p.extension().empty()) p += ".exe";
#endif
    return p;
}

std::string fileHash(const std::filesystem::path& p) {
    std::ifstream in(p, std::ios::binary);
    if (!in) return {};
    std::ostringstream ss;
    ss << in.rdbuf();
    return sha256Hex(ss.str());
}

// --run for --target uefi: boots <esp>/EFI/BOOT/BOOTX64.EFI in QEMU with OVMF firmware.
// Returns "" on success (QEMU ran and was closed), otherwise an error message.
std::string runUefiInQemu(const Config& config) {
    std::error_code ec;
    auto lower = [](std::string s) { for (auto& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c))); return s; };
    auto firstFile = [&](const std::vector<fs::path>& candidates) -> fs::path {
        for (const auto& c : candidates) if (fs::is_regular_file(c, ec)) return c;
        return {};
    };

    const fs::path efi = fs::absolute(fs::path(config.outputPath), ec);
    const fs::path bootDir = efi.parent_path();
    const fs::path efiDir = bootDir.parent_path();
    if (lower(bootDir.filename().string()) != "boot" || lower(efiDir.filename().string()) != "efi") {
        return "--run needs the output inside <folder>/EFI/BOOT/ so the firmware can find it (the default esp/EFI/BOOT/BOOTX64.EFI does). Got: " + efi.string();
    }
    const fs::path esp = efiDir.parent_path();

    // QEMU
    fs::path qemu(config.qemuPath);
    if (config.qemuPath.empty()) {
#ifdef _WIN32
        qemu = firstFile({"C:/Program Files/qemu/qemu-system-x86_64.exe", "C:/Program Files (x86)/qemu/qemu-system-x86_64.exe"});
        if (qemu.empty()) qemu = "qemu-system-x86_64";   // hope it is on PATH
#else
        qemu = firstFile({"/usr/bin/qemu-system-x86_64", "/usr/local/bin/qemu-system-x86_64"});
        if (qemu.empty()) qemu = "qemu-system-x86_64";
#endif
    } else if (!fs::is_regular_file(qemu, ec)) {
        return "--qemu: file not found: " + config.qemuPath;
    }

    // OVMF firmware
    fs::path ovmf(config.ovmfPath);
    if (config.ovmfPath.empty()) {
        std::vector<fs::path> dirs;
        if (qemu.has_parent_path()) dirs.push_back(qemu.parent_path() / "share");
        for (const char* d : {"/usr/share/OVMF", "/usr/share/edk2/x64", "/usr/share/edk2-ovmf/x64", "/usr/share/qemu", "/usr/share/edk2/ovmf"})
            dirs.emplace_back(d);
        std::vector<fs::path> candidates;
        for (const auto& d : dirs)
            for (const char* n : {"edk2-x86_64-code.fd", "OVMF_CODE.fd", "OVMF.fd"}) candidates.push_back(d / n);
        ovmf = firstFile(candidates);
        if (ovmf.empty()) return "Could not find the UEFI firmware (edk2-x86_64-code.fd / OVMF_CODE.fd). Pass --ovmf <file.fd>.";
    } else if (!fs::is_regular_file(ovmf, ec)) {
        return "--ovmf: file not found: " + config.ovmfPath;
    }

    std::string cmd = "\"" + qemu.string() + "\""
        " -drive \"if=pflash,format=raw,readonly=on,file=" + ovmf.string() + "\""
        " -drive \"format=raw,file=fat:rw:" + esp.string() + "\""
        " -device qemu-xhci -device usb-tablet"   // absolute pointer: no mouse grab needed, firmware exposes it
        " -net none -m 256 -serial stdio";
    console.log("Booting in QEMU (close its window to stop): " + esp.string());
    DEBUG_LOG("QEMU command: " + cmd);
#ifdef _WIN32
    const std::string shellCmd = "\"" + cmd + "\"";
#else
    const std::string& shellCmd = cmd;
#endif
    const int rc = std::system(shellCmd.c_str());
    if (rc != 0) return "QEMU exited with code " + std::to_string(rc) + ". Check --qemu / --ovmf, or run the command from --debug by hand.";
    return "";
}

// --target android: wraps the compiled library (config.androidLib) into a signed debug APK at config.outputPath.
// With --run it also installs the APK on the connected phone, starts it and prints the log.
// Returns "" on success, otherwise an error message.
std::string packageAndroidApk(const Config& config) {
    std::error_code ec;
    Toolchain::Locations loc;
    loc.explicitNdk = config.toolchainPath;
    if (loc.explicitNdk.empty()) {
        if (const char* v = std::getenv("ANDROID_NDK"); v && *v) loc.explicitNdk = v;
    }
    static int anchor = 0;
    const fs::path exeDir = fs::path(llvm::sys::fs::getMainExecutable(nullptr, &anchor)).parent_path();
    loc.bundledDir = Toolchain::defaultBundledDir(toolchainRoot(), exeDir);
    const Toolchain::AndroidToolchain tc = Toolchain::locateAndroid(loc);
    if (!tc.ready()) {
        std::string msg = "The Android tools are incomplete. Missing:";
        for (const auto& m : tc.missing()) msg += " " + m + ";";
        msg += " Run 'osengine --setup android' to install them.";
        return msg;
    }

#ifdef _WIN32
    const char* exe = ".exe";
#else
    const char* exe = "";
#endif
    auto run = [&](const std::vector<std::string>& parts, const char* what) -> std::string {
        std::string cmd;
        for (const auto& p : parts) cmd += (cmd.empty() ? "" : " ") + std::string("\"") + p + "\"";
        DEBUG_LOG(std::string(what) + ": " + cmd);
#ifdef _WIN32
        cmd = "\"" + cmd + "\"";
#endif
        if (std::system(cmd.c_str()) != 0) return std::string(what) + " failed.";
        return "";
    };

    const fs::path apk = fs::absolute(fs::path(config.outputPath), ec);
    const fs::path outDir = apk.parent_path();
    const fs::path lib = fs::absolute(fs::path(config.androidLib), ec);
    const fs::path stagingDir = lib.parent_path().parent_path().parent_path();   // <out>/staging
    if (!fs::is_regular_file(lib, ec)) return "The compiled library was not found: " + lib.string();

    const fs::path manifest = outDir / "AndroidManifest.xml";
    const fs::path unaligned = outDir / "unaligned.apk";
    // minSdkVersion 29: the engine uses native thread-local storage in the shared library.
    const int minSdk = std::max(Toolchain::androidPins().minApi, 29);
    {
        std::ofstream m(manifest, std::ios::binary);
        if (!m) return "Could not write " + manifest.string();
        m << "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
             "<manifest xmlns:android=\"http://schemas.android.com/apk/res/android\" package=\"" << config.androidPackage << "\"\n"
             "    android:versionCode=\"1\" android:versionName=\"1.0\">\n"
             "    <uses-sdk android:minSdkVersion=\"" << minSdk << "\" android:targetSdkVersion=\"" << Toolchain::androidPins().targetApi << "\" />\n"
             "    <uses-permission android:name=\"android.permission.MANAGE_EXTERNAL_STORAGE\" />\n"
             "    <uses-permission android:name=\"android.permission.READ_EXTERNAL_STORAGE\" android:maxSdkVersion=\"32\" />\n"
             "    <uses-permission android:name=\"android.permission.WRITE_EXTERNAL_STORAGE\" android:maxSdkVersion=\"29\" />\n"
             "    <application android:label=\"" << config.androidAppName << "\" android:hasCode=\"false\"\n"
             "        android:debuggable=\"true\" android:extractNativeLibs=\"true\" android:requestLegacyExternalStorage=\"true\">\n"
             "        <activity android:name=\"android.app.NativeActivity\" android:exported=\"true\" android:screenOrientation=\"fullSensor\"\n"
             "            android:configChanges=\"orientation|screenSize|screenLayout|smallestScreenSize|keyboard|keyboardHidden|uiMode|density\">\n"
             "            <meta-data android:name=\"android.app.lib_name\" android:value=\"main\" />\n"
             "            <intent-filter>\n"
             "                <action android:name=\"android.intent.action.MAIN\" />\n"
             "                <category android:name=\"android.intent.category.LAUNCHER\" />\n"
             "            </intent-filter>\n"
             "        </activity>\n"
             "    </application>\n"
             "</manifest>\n";
    }

    fs::remove(unaligned, ec);
    fs::remove(apk, ec);
    if (auto e = run({tc.aapt2().string(), "link", "--manifest", manifest.string(), "-I", tc.platform.path.string(), "-o", unaligned.string()}, "aapt2"); !e.empty()) return e;
    const fs::path jar = tc.java.path.parent_path() / (std::string("jar") + exe);
    if (auto e = run({jar.string(), "-uMf", unaligned.string(), "-C", stagingDir.string(), "lib"}, "Adding the library to the APK"); !e.empty()) return e;
    const fs::path zipalign = tc.buildTools.path / (std::string("zipalign") + exe);
    if (auto e = run({zipalign.string(), "-f", "4", unaligned.string(), apk.string()}, "zipalign"); !e.empty()) return e;

    // Debug keystore: the one Android Studio uses, created when missing.
    const char* home = std::getenv("USERPROFILE");
    if (!home || !*home) home = std::getenv("HOME");
    if (!home || !*home) return "Cannot find the home folder for the debug keystore.";
    const fs::path key = fs::path(home) / ".android" / "debug.keystore";
    if (!fs::is_regular_file(key, ec)) {
        fs::create_directories(key.parent_path(), ec);
        if (auto e = run({tc.keytool().string(), "-genkeypair", "-keystore", key.string(), "-storepass", "android", "-keypass", "android",
                          "-alias", "androiddebugkey", "-keyalg", "RSA", "-keysize", "2048", "-validity", "10000",
                          "-dname", "CN=Android Debug,O=Android,C=US"}, "keytool"); !e.empty()) return e;
    }
    if (auto e = run({tc.java.path.string(), "-jar", tc.apksignerJar().string(), "sign", "--ks", key.string(),
                      "--ks-pass", "pass:android", "--key-pass", "pass:android", apk.string()}, "apksigner"); !e.empty()) return e;

    fs::remove(unaligned, ec);
    fs::remove(manifest, ec);
    fs::remove(fs::path(apk).concat(".idsig"), ec);
    console.log("APK: " + apk.string());

    if (!config.runAfterBuild) return "";
    if (!tc.platformTools.found()) return "adb was not found, so the APK was not installed. Run 'osengine --setup android' or install the SDK platform-tools.";
    const std::string adb = tc.platformTools.path.string();
    if (auto e = run({adb, "install", "-r", apk.string()}, "adb install"); !e.empty()) return e + " Is the phone connected with USB debugging on?";
    run({adb, "logcat", "-c"}, "adb logcat -c");
    if (auto e = run({adb, "shell", "am", "start", "-n", config.androidPackage + "/android.app.NativeActivity"}, "Starting the app"); !e.empty()) return e;
    std::this_thread::sleep_for(std::chrono::seconds(3));
    run({adb, "logcat", "-d", "-s", "omniscript", "AndroidRuntime", "DEBUG"}, "adb logcat");
    return "";
}
} // namespace

} // namespace Omniscript
