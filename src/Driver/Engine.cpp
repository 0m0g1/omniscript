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
bool g_noCache = false;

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
struct DebugLogOptions {
    std::string dir;
    std::string file;
    bool toConsole = false;
};
DebugLogOptions g_debugLog;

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

thread_local Engine::ExecutionStats Engine::currentStats_;

const std::unordered_map<std::string_view, std::function<Engine::ParseResult(Config&, std::span<char*>&)>> 
Engine::ArgumentParser::argHandlers = {
    {"--watch", [](Config& config, std::span<char*>&) {
        config.hotReload.enabled = true;
        return ParseResult::Success;
    }},
    {"--watch-interval", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        int ms = 0;
        try { ms = std::stoi(args[0]); } catch (...) { return ParseResult::InvalidValue; }
        if (ms < 50) return ParseResult::InvalidValue;   // anything faster just burns CPU
        config.hotReload.pollInterval = std::chrono::milliseconds(ms);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--watch-inproc", [](Config& config, std::span<char*>&) {
        config.hotReload.enabled = true;
        config.hotReload.inProcess = true;
        return ParseResult::Success;
    }},
    {"--watch-child", [](Config& config, std::span<char*>&) {   // internal: passed by the supervisor
        config.hotReload.child = true;
        return ParseResult::Success;
    }},
    {"--watch-no-clear", [](Config& config, std::span<char*>&) {
        config.hotReload.clearScreen = false;
        return ParseResult::Success;
    }},
    {"--main-source", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.mainSourceFile = args[0];
        config.sourcePaths.push_back(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--source", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.sourcePaths.push_back(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--enable-modules", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.modules.enableModules = true;
        config.modules.modulePaths.push_back(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--incremental", [](Config& config, std::span<char*>&) {
        config.incremental.enabled = true;
        return ParseResult::Success;
    }},
    {"--cache-dir", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.enableCaching = true;
        config.cacheDirectory = args[0];
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--parallel-jobs", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        try {
            config.parallelJobs = std::stoi(args[0]);
            args = args.subspan(1);
            return ParseResult::Success;
        } catch (...) {
            return ParseResult::InvalidValue;
        }
    }},
    {"--profiler", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.profiler.type = ProfilerType::Perf; // Simplified
        if (!args.subspan(1).empty() && args[1][0] != '-') {
            config.profiler.outputPath = args[1];
            args = args.subspan(2);
        } else {
            args = args.subspan(1);
        }
        config.diagnostics.enableProfiling = true;
        return ParseResult::Success;
    }},
    {"--error-log", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.errorHandling.logToFile = true;
        config.errorHandling.errorLogPath = args[0];
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--max-errors", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        try {
            config.errorHandling.maxErrorCount = std::stoi(args[0]);
            args = args.subspan(1);
            return ParseResult::Success;
        } catch (...) {
            return ParseResult::InvalidValue;
        }
    }},
    {"--debug", handleDebugArgs},
    {"-d", handleDebugArgs},
    {"--log-dir", [](Config&, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        g_debugLog.dir = args[0];
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--log-file", [](Config&, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        g_debugLog.file = args[0];
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--debug-console", [](Config&, std::span<char*>&) {
        g_debugLog.toConsole = true;
        return ParseResult::Success;
    }},
    // -g: debug info (line tables, variables) for lldb / VS Code. Not --debug, which is compiler logging.
    {"-g", [](Config& config, std::span<char*>&) {
        config.debugInfo = true;
        return ParseResult::Success;
    }},
    {"--debug-info", [](Config& config, std::span<char*>&) {
        config.debugInfo = true;
        return ParseResult::Success;
    }},
    // Handlers in this table receive `args` starting at the token AFTER the option, so args[0] is the
    // option's value. (The old handleTargetArgs/handleOptimizationArgs/... functions compared args[0]
    // against the option name with `==` on a char*, which compares pointers and is always false, so
    // --target-os, -O, --emit-sharedlib, --gc, --safety etc. silently did nothing.)
    {"--target", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        const std::string_view name = args[0];
        if (name == "uefi") {
            // Freestanding UEFI application: COFF object, Win64 ABI, no C runtime.
            config.uefi = true;
            config.targetOS = TargetOS::Windows;
            config.targetArch = TargetArch::X86_64;
            config.mode = CompileMode::AOT;
            config.aot.outputFormat = OutputFormat::Executable;
            args = args.subspan(1);
            return ParseResult::Success;
        }
        const auto it = Engine::ArgumentParser::osMap.find(name);
        if (it == Engine::ArgumentParser::osMap.end()) return ParseResult::InvalidValue;
        config.targetOS = it->second;
        if (config.targetOS == TargetOS::Android) {
            // Android builds are 64-bit ARM shared libraries loaded by the app, not executables.
            if (config.targetArch == TargetArch::Auto) config.targetArch = TargetArch::ARM64;
            config.aot.outputFormat = OutputFormat::SharedLib;
        }
        config.mode = CompileMode::AOT;
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--toolchain", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.toolchainPath = args[0];   // folder with the linker/compiler tools, or the Android NDK root
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--target-arch", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.targetArch = parseTargetArch(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--target-os", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.targetOS = parseTargetOS(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--target-triple", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.targetTriple = args[0];   // the exact triple the user asked for wins over the generated one
        auto [arch, os] = parseTargetTriple(args[0]);
        config.targetArch = arch;
        config.targetOS = os;
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--optimization-level", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        try {
            config.optimization.level = std::stoi(args[0]);
            args = args.subspan(1);
            return ParseResult::Success;
        } catch (...) {
            return ParseResult::InvalidValue;
        }
    }},
    {"-O", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        try {
            config.optimization.level = std::stoi(args[0]);
            args = args.subspan(1);
            return ParseResult::Success;
        } catch (...) {
            return ParseResult::InvalidValue;
        }
    }},
    {"--gc", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.runtime.gcStrategy = parseGCStrategy(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--safety", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        config.runtime.safetyLevel = parseSafetyLevel(args[0]);
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--heap-size", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        auto sizeResult = parseSizeString(args[0]);
        if (!sizeResult) return ParseResult::InvalidValue;
        config.runtime.heapSize = *sizeResult;
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--stack-size", [](Config& config, std::span<char*>& args) {
        if (args.empty()) return ParseResult::MissingValue;
        auto sizeResult = parseSizeString(args[0]);
        if (!sizeResult) return ParseResult::InvalidValue;
        config.runtime.stackSize = *sizeResult;
        args = args.subspan(1);
        return ParseResult::Success;
    }},
    {"--enable-stack-protection", [](Config& config, std::span<char*>&) {
        config.security.enableStackProtection = true;
        return ParseResult::Success;
    }},
    {"--enable-cfi", [](Config& config, std::span<char*>&) {
        config.security.enableControlFlowIntegrity = true;
        return ParseResult::Success;
    }},
    {"--enable-asan", [](Config& config, std::span<char*>&) {
        config.security.enableAddressSanitizer = true;
        return ParseResult::Success;
    }},
    {"--enable-msan", [](Config& config, std::span<char*>&) {
        config.security.enableMemorySanitizer = true;
        return ParseResult::Success;
    }},
    {"--enable-tsan", [](Config& config, std::span<char*>&) {
        config.security.enableThreadSanitizer = true;
        return ParseResult::Success;
    }},
    {"--enable-ubsan", [](Config& config, std::span<char*>&) {
        config.security.enableUndefinedBehaviorSanitizer = true;
        return ParseResult::Success;
    }},
    {"--enable-pic", [](Config& config, std::span<char*>&) {
        config.security.enablePositionIndependentCode = true;
        return ParseResult::Success;
    }},
    {"--enable-lto", [](Config& config, std::span<char*>&) {
        config.aot.lto.enabled = true;
        return ParseResult::Success;
    }},
    {"--enable-pgo", [](Config& config, std::span<char*>&) {
        config.optimization.pgo.enabled = true;
        return ParseResult::Success;
    }},
    {"--enable-vectorization", [](Config& config, std::span<char*>&) {
        config.optimization.enableVectorization = true;
        return ParseResult::Success;
    }},
    {"--enable-inlining", [](Config& config, std::span<char*>&) {
        config.optimization.enableFunctionInlining = true;
        return ParseResult::Success;
    }},
    {"--enable-tail-calls", [](Config& config, std::span<char*>&) {
        config.optimization.enableTailCallOptimization = true;
        return ParseResult::Success;
    }},
    {"--fast-math", [](Config& config, std::span<char*>&) {
        config.optimization.fastMath = true;
        return ParseResult::Success;
    }},
    {"--emit-staticlib", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::StaticLib;
        return ParseResult::Success;
    }},
    {"--emit-sharedlib", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::SharedLib;
        return ParseResult::Success;
    }},
    {"--emit-assembly", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::Assembly;
        return ParseResult::Success;
    }},
    {"--emit-ir", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::LLVM_IR;
        return ParseResult::Success;
    }},
    {"--emit-object", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::ObjectFile;
        return ParseResult::Success;
    }},
    {"--emit-bitcode", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::Bitcode;
        return ParseResult::Success;
    }},
    {"--emit-wasm", [](Config& config, std::span<char*>&) {
        config.mode = CompileMode::AOT;
        config.aot.outputFormat = OutputFormat::WebAssembly;
        return ParseResult::Success;
    }}
};

const std::unordered_map<std::string_view, TargetArch> Engine::ArgumentParser::archMap{
    {"x86_64", TargetArch::X86_64},
    {"arm64", TargetArch::ARM64},
    {"aarch64", TargetArch::ARM64},
    {"x86_32", TargetArch::X86_32},
    {"i386", TargetArch::X86_32},
    {"arm32", TargetArch::ARM32},
    {"arm", TargetArch::ARM32},
    {"riscv64", TargetArch::RISCV64},
    {"wasm32", TargetArch::WASM32},
    {"wasm64", TargetArch::WASM64},
    {"auto", TargetArch::Auto}
};

const std::unordered_map<std::string_view, TargetOS> Engine::ArgumentParser::osMap{
    {"linux", TargetOS::Linux},
    {"windows", TargetOS::Windows},
    {"win32", TargetOS::Windows},
    {"macos", TargetOS::MacOS},
    {"darwin", TargetOS::MacOS},
    {"freebsd", TargetOS::FreeBSD},
    {"android", TargetOS::Android},
    {"ios", TargetOS::iOS},
    {"wasm", TargetOS::WebAssembly},
    {"webassembly", TargetOS::WebAssembly},
    {"auto", TargetOS::Auto}
};

const std::unordered_map<std::string_view, GCStrategy> Engine::ArgumentParser::gcMap{
    {"none", GCStrategy::None},
    {"refcounting", GCStrategy::RefCounting},
    {"marksweep", GCStrategy::MarkSweep},
    {"generational", GCStrategy::Generational},
    {"incremental", GCStrategy::Incremental}
};

const std::unordered_map<std::string_view, SafetyLevel> Engine::ArgumentParser::safetyMap{
    {"unsafe", SafetyLevel::Unsafe},
    {"minimal", SafetyLevel::Minimal},
    {"standard", SafetyLevel::Standard},
    {"paranoid", SafetyLevel::Paranoid}
};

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

std::expected<Config, std::string> 
Engine::parseArguments(int argc, char* argv[]) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    if (argc > MAX_ARGS) OMNISCRIPT_UNLIKELY {
        return std::unexpected("Too many arguments (" + std::to_string(argc - 1) + " given, the limit is " + std::to_string(MAX_ARGS) + ").");
    }

    // `os pkg <command>` (alias `pckg`) and the shortcuts `os install` / `os i`: package manager. Only as the
    // FIRST argument, so `os main.os pkg` still passes `pkg` to the script.
    if (argc > 1) {
        const std::string_view first = argv[1];
        if (first == "pkg" || first == "pckg" || first == "install" || first == "i") {
            std::exit(runPkgCli(argc, argv));
        }
    }

    if (hasFlag(argc, argv, "--format") || hasFlag(argc, argv, "--format-all")) {
        std::exit(runFormatCli(argc, argv, {toolchainRoot().string()}));
    }

    Config config;
    config.rawArgs.assign(argv, argv + argc);
    bool fileSpecified = false;
    bool clearCache = false;
    g_noCache = false;
    config.targetArch = TargetArch::Auto;
    config.targetOS = TargetOS::Auto;
    perf::ScopedTimer parseTimer(currentStats_.parseTime);

    for (int i = 1; i < argc; ++i) {
        std::string_view arg(argv[i]);

        // Once a source file is given, every remaining token belongs to the script, including a "--"
        // (`os main.os -- -n file` must hand "--" to the script so it can end its own options).
        if (fileSpecified) {
            for (int j = i; j < argc; ++j)
                config.scriptArgs.emplace_back(argv[j]);
            break;
        }
        // Before any source file, "--" ends the engine's own options: what follows is the script's.
        if (arg == "--") {
            for (int j = i + 1; j < argc; ++j)
                config.scriptArgs.emplace_back(argv[j]);
            break;
        }

        auto handlerIt = ArgumentParser::argHandlers.find(arg);
        if (handlerIt != ArgumentParser::argHandlers.end()) {
            std::span<char*> args(argv + i + 1, argc - i - 1);
            auto result = handlerIt->second(config, args);
            if (result != ParseResult::Success) {
                currentStats_.result = result;
                const bool hasValue = i + 1 < argc;
                return std::unexpected(describeOptionError(std::string(arg), hasValue ? argv[i + 1] : "", hasValue,
                                                           result == ParseResult::MissingValue));
            }
            // The handler shrinks `args` by the tokens it consumed: skip exactly that many.
            // (Computed in int: the old size_t expression came out as -consumed, which moved `i` BACK,
            //  so `--target linux` re-parsed itself forever.)
            i += (argc - i - 1) - static_cast<int>(args.size());
        } else if (arg == "--verbose") {
            config.diagnostics.verbose = true;
        } else if (arg == "--diag-json") {
            console.setDiagJson(true);   // one JSON object per diagnostic on stdout; logs go to stderr
        } else if (arg == "--execute") {
            config.mode = CompileMode::JIT;
        } else if (arg == "--make") {
            config.mode = CompileMode::AOT;
        } else if (arg == "--dry") {
            config.mode = CompileMode::DryCompile;
        } else if (arg == "--safety-check" || arg == "--safety-warnings") {
            SafeRegions::checkEverything() = true;
        } else if (arg == "--no-bounds-warnings") {
            SafeRegions::boundsGuesses() = false;
        } else if (arg == "--fix") {
            FixSuggestions::enabled() = true;
        } else if (arg == "--no-cache") {
            g_noCache = true;
        } else if (arg == "--clear-cache") {
            clearCache = true;
        } else if (arg == "--native") {
            config.cpuFeatures = "native";
        } else if (arg == "--version") {
            printVersion();
            std::exit(0);
        } else if (arg == "--help") {
            printUsage();
            std::exit(0);
        } else if (arg == "--list-targets") {
            listTargets();
            std::exit(0);
        } else if (arg == "--setup") {
            std::string setupError;
            const int code = runSetupCommand(argc, argv, i, config, setupError);
            if (code < 0) return std::unexpected(setupError);
            std::cout.flush();
            std::exit(code);
        } else if (arg == "--show-host-info") {
            // Assuming TargetInfo::printHostInfo exists
            std::exit(0);
        } else if (arg == "--all" || arg == "--html" || arg == "--split") {
            // flags read by the --doc* options (they scan the whole command line); ignored otherwise
        } else if (arg == "--kind" || arg == "--limit") {
            ++i;   // value is read by the --doc* options
        } else if (arg == "--doc") {
            // --doc <module or file> [-o <file.md>]: print the file's /// docs as Markdown, then exit.
            // <module> may be written like an import: "std/Console" -> standard/1/Console.os
            if (i + 1 >= argc) return std::unexpected("--doc needs a module or file, e.g. --doc std/Console or --doc ./standard/1/Console.os");
            const std::string target = argv[++i];
            if (const auto problem = pathProblem("--doc", target, resolveDocTarget(target)); !problem.empty()) {
                return std::unexpected(problem);
            }
            std::string docOut;
            for (int j = 1; j + 1 < argc; ++j) {
                const std::string_view a(argv[j]);
                if (a == "-o" || a == "--output") docOut = argv[j + 1];
            }
            bool html = false;
            for (int j = 1; j < argc; ++j) {
                if (std::string_view(argv[j]) == "--html") html = true;
            }
            std::string markdown, docError;
            const bool docOk = html ? generateDocsHtml(resolveDocTarget(target), markdown, docError)
                                    : generateDocsMarkdown(resolveDocTarget(target), markdown, docError);
            if (!docOk) {
                return std::unexpected("--doc: " + docError);
            }
            if (docOut.empty()) {
                std::cout << markdown;
            } else {
                std::ofstream out(docOut, std::ios::binary);   // UTF-8, no BOM
                if (!out) return std::unexpected("Cannot write '" + docOut + "'");
                out << markdown;
            }
            std::exit(0);
        } else if (arg == "--doc-all") {
            // --doc-all <root file> [--split] [--html] [-o <file | dir>]: document a whole library, then exit.
            // Every file the root imports/includes is documented once, sorted alphabetically.
            //   --doc-all standard/1/std.os                 -> docs/std.md
            //   --doc-all standard/1/std.os --split         -> docs/std/index.md + one .md per module
            //   --doc-all standard/1/std.os --split -o out  -> out/index.md + ...
            //   add --html for web pages with a sidebar and search (docs/std.html, or docs/std/index.html with --split)
            if (i + 1 >= argc) return std::unexpected("--doc-all needs a root file, e.g. --doc-all ./standard/1/std.os");
            const std::string rootArg = argv[++i];
            const std::string rootFile = resolveDocTarget(rootArg);
            if (const auto problem = pathProblem("--doc-all", rootArg, rootFile); !problem.empty()) {
                return std::unexpected(problem);
            }
            bool split = false;
            bool html = false;
            std::string docOut;
            for (int j = 1; j < argc; ++j) {
                const std::string_view a(argv[j]);
                if (a == "--split") split = true;
                else if (a == "--html") html = true;
                else if ((a == "-o" || a == "--output") && j + 1 < argc) docOut = argv[j + 1];
            }
            if (docOut.empty()) {
                const std::string stem = std::filesystem::path(rootFile).stem().string();
                docOut = split ? "docs/" + stem : "docs/" + stem + (html ? ".html" : ".md");
            }
            std::string docError;
            if (!generateLibraryDocs(rootFile, docOut, split, html, docError)) {
                return std::unexpected("--doc-all: " + docError);
            }
            std::cout << "Wrote " << docOut << "\n";
            std::exit(0);
        } else if (arg == "--doc-search") {
            // --doc-search <root file> <query> [--kind <kind>] [--limit <n>]: find documented items, then exit.
            //   --doc-search standard/1/std.os "read file"
            //   --doc-search standard/1/std.os String.trim --kind method --limit 5
            // <kind>: module, function, method, struct, class, enum, field, constant, variable,
            //         type (struct/class/enum), member (method/field)
            if (i + 2 >= argc) return std::unexpected("--doc-search needs a root file and a query, e.g. --doc-search ./standard/1/std.os trim  (optional: --kind <kind> --limit <n>)");
            const std::string rootArg = argv[++i];
            const std::string rootFile = resolveDocTarget(rootArg);
            if (const auto problem = pathProblem("--doc-search", rootArg, rootFile); !problem.empty()) {
                return std::unexpected(problem);
            }
            const std::string query = argv[++i];
            std::string kind;
            size_t limit = 0;
            for (int j = 1; j + 1 < argc; ++j) {
                const std::string_view a(argv[j]);
                if (a == "--kind") kind = argv[j + 1];
                else if (a == "--limit") {
                    try { limit = std::stoul(argv[j + 1]); }
                    catch (...) { return std::unexpected("Invalid value for argument: --limit"); }
                }
            }
            std::string result, docError;
            if (!searchLibraryDocs(rootFile, query, kind, limit, result, docError, console.isColorEnabled(), hasFlag(argc, argv, "--all"))) {
                return std::unexpected("--doc-search: " + docError);
            }
            std::cout << result;
            std::exit(0);
        } else if (arg == "--doc-list") {
            // --doc-list <root file> [--kind <kind>] [-o <file.md>]: one Markdown file listing everything
            // that is documented (module by module, one line per item), then exit. Good for showing
            // people what a library offers.
            //   --doc-list standard/1/std.os                      -> docs/std-index.md
            //   --doc-list standard/1/std.os --kind function    -> only functions
            //   --doc-list standard/1/std.os -o -                 -> print to the console instead
            if (i + 1 >= argc) return std::unexpected("--doc-list needs a root file, e.g. --doc-list ./standard/1/std.os");
            const std::string rootArg = argv[++i];
            const std::string rootFile = resolveDocTarget(rootArg);
            if (const auto problem = pathProblem("--doc-list", rootArg, rootFile); !problem.empty()) {
                return std::unexpected(problem);
            }
            std::string kind, docOut;
            for (int j = 1; j + 1 < argc; ++j) {
                const std::string_view a(argv[j]);
                if (a == "--kind") kind = argv[j + 1];
                else if (a == "-o" || a == "--output") docOut = argv[j + 1];
            }
            if (docOut.empty()) {
                docOut = "docs/" + std::filesystem::path(rootFile).stem().string() + "-index.md";
            }
            std::string result, docError;
            if (!listLibraryDocs(rootFile, kind, result, docError, hasFlag(argc, argv, "--all"))) {
                return std::unexpected("--doc-list: " + docError);
            }
            if (docOut == "-") {
                std::cout << result;
            } else {
                const std::filesystem::path outFile(docOut);
                std::error_code ec;
                if (outFile.has_parent_path()) std::filesystem::create_directories(outFile.parent_path(), ec);
                std::ofstream out(outFile, std::ios::binary);   // UTF-8, no BOM
                if (!out) return std::unexpected("Cannot write '" + docOut + "'");
                out << result;
                std::cout << "Wrote " << docOut << "\n";
            }
            std::exit(0);
        } else if (arg == "--doc-show") {
            // --doc-show <module or file> [--kind <kind>]: list everything documented in ONE file on the
            // console (kind, signature, summary, line), then exit. <module> may be written like an import.
            //   --doc-show std/Console
            //   --doc-show ./standard/1/String.os --kind method
            if (i + 1 >= argc) return std::unexpected("--doc-show needs a module or file, e.g. --doc-show std/Console or --doc-show ./standard/1/Console.os");
            const std::string target = argv[++i];
            const std::string file = resolveDocTarget(target);
            if (const auto problem = pathProblem("--doc-show", target, file); !problem.empty()) {
                return std::unexpected(problem);
            }
            std::string kind;
            for (int j = 1; j + 1 < argc; ++j) {
                if (std::string_view(argv[j]) == "--kind") kind = argv[j + 1];
            }
            std::string result, docError;
            if (!showFileDocs(file, target, kind, hasFlag(argc, argv, "--all"), console.isColorEnabled(), result, docError)) {
                return std::unexpected("--doc-show: " + docError);
            }
            std::cout << result;
            std::exit(0);
        } else if (arg == "--entry") {
            if (i + 1 >= argc) return std::unexpected("--entry needs a function name, e.g. --entry main.");
            config.entry = argv[++i];
        } else if (arg == "--output" || arg == "-o") {
            if (i + 1 >= argc) return std::unexpected("--output needs a file path, e.g. -o out.exe.");
            config.outputPath = argv[++i];
        } else if (arg == "--run") {
            config.runAfterBuild = true;
        } else if (arg == "--qemu") {
            if (i + 1 >= argc) return std::unexpected("--qemu needs the path of qemu-system-x86_64.");
            config.qemuPath = argv[++i];
        } else if (arg == "--ovmf") {
            if (i + 1 >= argc) return std::unexpected("--ovmf needs the path of the OVMF/edk2 .fd firmware file.");
            config.ovmfPath = argv[++i];
        } else if (arg == "--keep-obj") {
            config.keepIntermediateFiles = true;
        } else if (arg == "--log-asm") {
            config.diagnostics.logAsm = true;
        } else if (arg == "--log-final-code") {
            config.diagnostics.logFinalCode = true;
        } else if (arg == "--show-metadata") {
            config.diagnostics.showMetadata = true;
        } else if (arg == "--enable-parallel-gc") {
            config.runtime.enableParallelGC = true;
        } else if (arg == "--enable-concurrent-gc") {
            config.runtime.enableConcurrentGC = true;
        } else if (arg == "-" || !arg.starts_with("-")) {
            config.filePath = std::string(arg);
            config.sourcePaths.push_back(std::string(arg));
            fileSpecified = true;
        } else {
            static const char* const otherOptions[] = {
                "--verbose", "--diag-json", "--execute", "--make", "--dry", "--safety-check", "--safety-warnings", "--no-bounds-warnings", "--fix", "--native", "--version", "--help", "--list-targets", "--setup", "--show-host-info",
                "--doc", "--doc-all", "--doc-search", "--doc-list", "--doc-show", "--all", "--entry", "--output", "--keep-obj", "--log-asm",
                "--run", "--qemu", "--ovmf",
                "--log-final-code", "--show-metadata", "--no-cache", "--clear-cache", "--enable-parallel-gc", "--enable-concurrent-gc"};
            std::vector<std::string> known;
            for (const auto& entry : ArgumentParser::argHandlers) known.emplace_back(entry.first);
            for (const char* o : otherOptions) known.emplace_back(o);
            std::string msg = "Unknown option '" + std::string(arg) + "'.";
            const std::string suggestion = closestOption(std::string(arg), known);
            if (!suggestion.empty()) msg += " Did you mean '" + suggestion + "'?";
            msg += " Run with --help to see all options.";
            return std::unexpected(msg);
        }
    }

    if (clearCache) {
        const std::string entryFile = config.sourcePaths.empty() ? std::string() : config.sourcePaths[0];
        const std::string dir = BuildCache::directoryFor(entryFile, customCacheDir(config));
        const size_t removed = BuildCache::clear(dir);
        console.log("Cleared " + std::to_string(removed) + " cache entries from " + dir);
        if (config.sourcePaths.empty()) std::exit(0);
    }

    if (!fileSpecified && config.sourcePaths.empty()) OMNISCRIPT_UNLIKELY {
        return std::unexpected("No source file given. Usage: omniscript [options] <file>  (use '-' to read from stdin, --help for all options).");
    }

    for (const auto& source : config.sourcePaths) {   // fail early, with a clear reason, if a source cannot be read
        if (source == "-") continue;
        if (const auto problem = pathProblem("Source file", source, source); !problem.empty()) {
            return std::unexpected(problem);
        }
    }

    if (config.mode == CompileMode::None) {
        config.mode = CompileMode::JIT;
    }

    if (config.mainSourceFile.empty() && !config.sourcePaths.empty()) {
        config.mainSourceFile = config.sourcePaths[0];
    }

    // Open the --debug log now, before the target/config detection below starts writing debug lines.
    startDebugLog(config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile);

    if (config.runAfterBuild && !config.uefi) {
        return std::unexpected("--run currently works with --target uefi only. Example: osengine --target uefi --run file.os");
    }
    if (config.uefi) {
        if (config.entry.empty()) config.entry = "efi_main";
        if (config.outputPath.empty() || config.outputPath == "a.out") {
            // <folder of the .os file>/esp/EFI/BOOT/BOOTX64.EFI, not the folder the compiler was launched from.
            const std::string src = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
            const fs::path base = (src.empty() || src == "-") ? fs::path(".") : fs::path(src).parent_path();
            config.outputPath = (base / "esp" / "EFI" / "BOOT" / "BOOTX64.EFI").generic_string();
        }
        // The manual flow that works uses -O 0; the default (-O 3) is for hosted programs.
        if (!hasFlag(argc, argv, "-O") && !hasFlag(argc, argv, "--optimization-level"))
            config.optimization.level = 0;
    }

    // A debug build steps line by line: -O 0 unless -O was given explicitly.
    if (config.debugInfo && !hasFlag(argc, argv, "-O") && !hasFlag(argc, argv, "--optimization-level"))
        config.optimization.level = 0;

    // Both only inspect the program, whatever mode flag came with them.
    if (SafeRegions::checkEverything() || FixSuggestions::enabled()) config.mode = CompileMode::DryCompile;

    console.setKeepGoing(config.isDryRun());

    resolveTargetConfiguration(config);
    if ((config.outputPath.empty() || config.outputPath == "a.out") && config.isAOTMode()) {
        setDefaultOutputPath(config);   // sphere.os -> sphere.exe (Windows), sphere (Linux), ...
    }
    config.autoConfigureForTarget();
    std::string validationError;
    if (!config.validate(validationError)) OMNISCRIPT_UNLIKELY {
        return std::unexpected("Invalid combination of options: " + validationError);
    }
    printConfigDebugInfo(config);
    trackResourceUsage(currentStats_);
    return config;
}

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

std::expected<Engine::ExecutionStats, std::string>
Engine::run(const Config& config) noexcept {
    try {
        return runImpl(config);
    } catch (const Console::FatalDiagnostic& e) {   // only thrown in watch mode (see Console::setThrowOnFatal)
        currentStats_.result = ParseResult::ConfigurationError;
        return std::unexpected(std::string("Fatal diagnostic: ") + e.what());
    } catch (const std::exception& e) {              // the JIT backend throws std::runtime_error on failure
        currentStats_.result = ParseResult::ConfigurationError;
        error::globalErrorCollector.addError(error::Severity::Error, e.what(), "Execution");
        return std::unexpected(std::string("Compilation/execution failed: ") + e.what());
    } catch (...) {
        currentStats_.result = ParseResult::ConfigurationError;
        return std::unexpected("Compilation/execution failed: unknown exception");
    }
}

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

void Engine::runSupervised(const Config& config, const std::atomic<bool>& stop) noexcept {
    using namespace std::chrono;
    try {
        // The child gets our exact command line, minus the watch flags, plus the internal marker.
        std::vector<std::string> childArgs;
        for (size_t i = 1; i < config.rawArgs.size(); ++i) {
            const std::string& a = config.rawArgs[i];
            if (a == "--watch" || a == "--watch-inproc" || a == "--watch-no-clear") continue;
            if (a == "--watch-interval") { ++i; continue; }   // skip its value too
            childArgs.push_back(a);
        }
        childArgs.push_back("--watch-child");

        const std::string exe = currentExecutable(config);
        const auto interval = config.hotReload.pollInterval;
        const auto slice = std::min<milliseconds>(interval, milliseconds(100));   // Ctrl-C responsiveness

        // The child appends every module file it resolves to this file; we watch those too.
        const fs::path depsPath = fs::temp_directory_path() /
#ifdef _WIN32
            ("omniscript-deps-" + std::to_string(static_cast<unsigned long>(GetCurrentProcessId())) + ".txt");
        SetEnvironmentVariableA("OMNISCRIPT_DEPS_FILE", depsPath.string().c_str());
#else
            ("omniscript-deps-" + std::to_string(static_cast<unsigned long>(getpid())) + ".txt");
        setenv("OMNISCRIPT_DEPS_FILE", depsPath.string().c_str(), 1);
#endif
        auto readDeps = [&] {
            std::vector<std::string> v;
            std::ifstream in(depsPath);
            std::string line;
            while (std::getline(in, line)) {
                if (!line.empty() && line.back() == '\r') line.pop_back();
                if (!line.empty()) v.push_back(line);
            }
            return v;
        };

        ChildProcess child;
        auto launch = [&] {
            { std::ofstream clearDeps(depsPath, std::ios::trunc); }   // fresh list for this run
            if (!child.start(exe, childArgs)) console.error("[fail] Could not start the program process");
        };

        StampMap stamps = snapshotSources(config);   // before the first launch: a save during startup is not lost
        console.info("Watching " + std::to_string(stamps.size()) + " file(s). Ctrl-C to stop.");
        launch();

        bool reportedExit = false;
        auto next = steady_clock::now() + interval;
        while (!stop.load(std::memory_order_acquire)) {
            std::this_thread::sleep_for(slice);

            int code = 0;
            if (!reportedExit && child.exited(code)) {
                console.info("[exit] program ended with code " + std::to_string(code) +
                             ". Waiting for changes... (Ctrl-C to stop)");
                reportedExit = true;
            }

            if (steady_clock::now() < next) continue;
            next += interval;
            const StampMap current = snapshotSources(config, readDeps());
            bool changed = false;
            for (const auto& [path, stamp] : stamps) {
                auto it = current.find(path);
                if (it == current.end() || !(it->second == stamp)) { changed = true; break; }
            }
            if (!changed) {
                for (const auto& [path, stamp] : current) stamps.emplace(path, stamp);   // newly imported files join the watch set
                continue;
            }

            std::this_thread::sleep_for(milliseconds(100));   // let the editor finish writing
            stamps = snapshotSources(config);                 // imports are re-discovered by the new child
            child.terminate();                                // waits, so the port is free again
            if (config.hotReload.clearScreen) std::cout << "\033[2J\033[H" << std::flush;
            console.info("Change detected, restarting...");
            launch();
            reportedExit = false;
        }
        child.terminate();
        std::error_code rmEc;
        fs::remove(depsPath, rmEc);
    } catch (...) {
        console.error("[fail] watch supervisor stopped unexpectedly");
    }
}

std::expected<Engine::ExecutionStats, std::string>
Engine::runWithHotReload(const Config& config, const std::atomic<bool>& stop) noexcept {
    using namespace std::chrono;
    ExecutionStats last{};
    console.setErrorDisplayLimit(config.hotReload.maxDisplayedErrors);
    console.setThrowOnFatal(true);   // a runtime/fatal diagnostic must not exit() the watcher

    bool firstBuild = true;
    while (!stop.load(std::memory_order_acquire)) {
        // Snapshot BEFORE building so a save that lands mid-build still triggers the next one.
        const StampMap stamps = snapshotSources(config);

        // Fresh slate: this is what stops old errors from poisoning "Gate 1" and from piling up on screen.
        console.beginBuild();
        error::globalErrorCollector.clear();
        if (config.hotReload.clearScreen && !firstBuild) std::cout << "\033[2J\033[H" << std::flush;
        firstBuild = false;

        const auto start = steady_clock::now();
        auto result = run(config);
        console.printSuppressedSummary();
        const auto ms = duration_cast<milliseconds>(steady_clock::now() - start).count();

        if (!result) {
            console.error("[fail] " + result.error());
        } else if (console.getErrorCount() > 0) {
            console.error("[fail] " + std::to_string(console.getErrorCount()) + " error(s)");
        } else {
            last = *result;
            console.info("[ok] built and ran in " + std::to_string(ms) + "ms");
        }

        console.info("Watching for changes... (Ctrl-C to stop)");
        if (!waitForChange(config, stamps, stop)) break;
        std::this_thread::sleep_for(milliseconds(100));   // let the editor finish writing
        console.info("Change detected, rebuilding...");
    }
    console.setThrowOnFatal(false);
    return last;
}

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
} // namespace

std::expected<Engine::ExecutionStats, std::string>
Engine::runImpl(const Config& config) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    currentStats_ = {};
    perf::ScopedTimer totalTimer(currentStats_.totalTime);

    // On unless --no-cache. JIT: run the saved object. AOT: keep the existing output.
    const bool aotCache = config.mode == CompileMode::AOT && config.multiTargets.empty() &&
        !config.diagnostics.logAsm;
    const bool useCache = !g_noCache && (aotCache || (config.isJITMode() && !config.isAOTMode())) &&
        !config.isHybridMode() && !config.diagnostics.logFinalCode &&
        !config.hotReload.enabled && !config.hotReload.child &&   // the watcher needs the imports re-read
        config.filePath != "-";                                   // stdin cannot be re-hashed
    BuildCache& cache = BuildCache::global();
    cache.reset();
    if (useCache) {
        const std::string entryFile = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
        cache.begin(BuildCache::directoryFor(entryFile, customCacheDir(config)),
                    cacheSettings(config), compilerStamp());
        if (aotCache) {
            // The entry stores the output's hash, so a deleted or replaced output is rebuilt.
            auto build = cache.load(false);
            if (build && fileHash(aotOutputFile(config)) == build->object) {
                console.log("Up to date: " + aotOutputFile(config).string());
                currentStats_.result = ParseResult::Success;
                if (config.runAfterBuild) {
                    if (const std::string runError = runUefiInQemu(config); !runError.empty()) return std::unexpected(runError);
                }
                return currentStats_;
            }
        } else if (auto build = cache.load()) {
            auto backend = std::make_shared<LLVMJITBackend>();
            backend->initialize();
            if (backend->executeCached(*build, config)) {
                currentStats_.result = ParseResult::Success;
                return currentStats_;
            }
        }
    }

    if (const std::string moduleError = configureModules(config); !moduleError.empty()) {
        currentStats_.result = ParseResult::ConfigurationError;
        return std::unexpected("Package manifest (omni.json) is invalid: " + moduleError);
    }

    resetInterfaceRegistries();   // process-wide parser registries: start every program from empty (once, not per source file)
    const auto parseStart = std::chrono::steady_clock::now();
    std::vector<std::shared_ptr<Statement>> statements;
    {   // scope so parseTimer is destroyed exactly once, at the closing brace
    perf::ScopedTimer parseTimer(currentStats_.parseTime);
    for (const auto& source : config.sourcePaths.empty() ? std::vector<std::string>{config.filePath} : config.sourcePaths) {
        auto sourceResult = readSourceCode({.filePath = source, .mainSourceFile = source});
        if (!sourceResult) OMNISCRIPT_UNLIKELY {
            currentStats_.result = ParseResult::FileAccessError;
            error::globalErrorCollector.addError(error::Severity::Error, sourceResult.error(), "Source reading");
            return std::unexpected("Failed to read source: " + sourceResult.error());
        }
        cache.record(source);
        Lexer lexer(*sourceResult, source);
        Parser parser(lexer);
        parser.setDebugMode(config.diagnostics.debugMode);
        auto parsed = parser.parse();

        // Expand `extern "lib.h" { }` blocks into real declarations
        // (headers are searched relative to this source file first).
        {
            extern_support::ResolverConfig resolverCfg;
            resolverCfg.debugPrint = config.diagnostics.debugMode;
            resolverCfg.debugOut   = &std::cout;
            extern_support::ExternResolver resolver(
                std::move(resolverCfg),
                fs::path(source).parent_path().string());
            resolver.expand(parsed);
        }

        statements.insert(statements.end(), parsed.begin(), parsed.end());
        // for (const auto& err : parser.getErrors()) {
        //     error::globalErrorCollector.addError(error::Severity::Error, err.message, err.context);
        // }
    }
    }   // parseTimer destroyed here
    if (std::getenv("OMNISCRIPT_TIMINGS")) {
        std::cerr << "[timings] parse_ms=" << std::chrono::duration<double, std::milli>(
            std::chrono::steady_clock::now() - parseStart).count() << std::endl;
    }

    // Gate 1: stop if lexing/parsing/extern expansion reported errors.
    // (Parser errors are reported through the console; if your Parser keeps
    // its own list, re-enable the getErrors() loop above instead.)
    if (console.getErrorCount() > 0) OMNISCRIPT_UNLIKELY {
        currentStats_.result = ParseResult::ConfigurationError;
        return std::unexpected("Parsing failed with " +
            std::to_string(console.getErrorCount()) + " error(s); nothing was compiled or executed.");
    }

    if (config.diagnostics.verbose) OMNISCRIPT_UNLIKELY {
        // parser.printParseTree();
        // parser.printTokenStream();
    }
    if (config.diagnostics.debugMode) OMNISCRIPT_LIKELY {
        printConfigDebugInfo(config);
    }

    perf::MemoryTracker memTracker;
    perf::ScopedTimer compileTimer(currentStats_.compileTime);
    // A dry run goes through the JIT front end, which stops before running anything.
    if (!config.isDryRun() && (config.isAOTMode() || config.isHybridMode())) {
        Compiler compiler;
        auto compileResult = config.parallelJobs > 1 ? 
            compiler.compileParallel(statements, config, config.parallelJobs) :
            compiler.compile(statements, config, 
                [](const std::string& phase, double progress) {
                    if (console.isDebugging()) {
                        DEBUG_LOG("Compilation progress: " + phase + " (" + 
                                std::to_string(static_cast<int>(progress)) + "%)");
                    }
                });
        if (!compileResult) OMNISCRIPT_UNLIKELY {
            currentStats_.result = ParseResult::ConfigurationError;
            error::globalErrorCollector.addError(error::Severity::Error, compileResult.error(), "Compilation");
            return std::unexpected("Compilation failed: " + compileResult.error());
        }
        if (console.getErrorCount() > 0) OMNISCRIPT_UNLIKELY {
            currentStats_.result = ParseResult::ConfigurationError;
            return std::unexpected("Compilation reported " +
                std::to_string(console.getErrorCount()) + " error(s); output is not valid.");
        }
        currentStats_.compileTime = compileResult->totalTime;
        if (useCache && aotCache) {
            const std::string hash = fileHash(aotOutputFile(config));
            if (!hash.empty()) cache.store({hash, "aot"});
        }
        DEBUG_LOG("Compilation progress: Done (100%)");
        if (config.runAfterBuild) {
            if (const std::string runError = runUefiInQemu(config); !runError.empty()) {
                currentStats_.result = ParseResult::ConfigurationError;
                return std::unexpected(runError);
            }
        }
        if (config.mode == CompileMode::AOT) {
            if (config.diagnostics.verbose) console.log("Compilation done. Output emitted to: " + config.outputPath);
        }
    } else if (config.isJITMode() || config.isDryRun()) {
        if (config.diagnostics.debugMode) {
            DEBUG_LOG("JIT execution using target: " + config.getTargetSummary());
        }
        auto backend = std::make_shared<LLVMJITBackend>();
        backend->initialize();   // TODO: if initialize() returns a status, check it here
        auto jitStart = std::chrono::steady_clock::now();
        backend->execute(statements, config);
        auto jitEnd = std::chrono::steady_clock::now();
        if (console.getErrorCount() > 0) OMNISCRIPT_UNLIKELY {
            currentStats_.result = ParseResult::ConfigurationError;
            return std::unexpected("Execution reported " +
                std::to_string(console.getErrorCount()) + " error(s).");
        }
        currentStats_.compileTime = std::chrono::duration_cast<std::chrono::milliseconds>(jitEnd - jitStart);
        if (config.isDryRun()) console.log("Dry run complete: no errors, " + std::to_string(console.getWarningCount()) + " warning(s).");
    }

    currentStats_.memoryUsage = memTracker.getPeakUsage();
    currentStats_.result = ParseResult::Success;
    return currentStats_;
}

std::expected<size_t, std::string> Engine::parseSizeString(std::string_view sizeStr) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    if (sizeStr.empty()) {
        OMNISCRIPT_UNLIKELY
        return std::unexpected("Empty size string");
    }
    if (sizeStr.back() >= '0' && sizeStr.back() <= '9') {
        try {
            return std::stoull(std::string(sizeStr));
        } catch (...)  {
            OMNISCRIPT_UNLIKELY
            return std::unexpected("Invalid numeric value");
        }
    }
    auto suffixPos = sizeStr.find_first_not_of("0123456789.");
    if (suffixPos == 0) {
        OMNISCRIPT_UNLIKELY
        return std::unexpected("Invalid size string: no numeric part");
    }
    double value;
    try {
        value = std::stod(std::string(sizeStr.substr(0, suffixPos)));
    } catch (...) {
        OMNISCRIPT_UNLIKELY 
        return std::unexpected("Invalid numeric value");
    }
    if (value < 0) {
        OMNISCRIPT_UNLIKELY 
        return std::unexpected("Size cannot be negative");
    }
    size_t multiplier = 1;
    if (suffixPos != std::string_view::npos) {
        auto suffix = sizeStr.substr(suffixPos);
        std::string suffixUpper;
        suffixUpper.reserve(suffix.size());
        std::transform(suffix.begin(), suffix.end(), std::back_inserter(suffixUpper),
                      [](char c) { return std::toupper(c); });
        if (suffixUpper == "B" || suffixUpper.empty()) {
            multiplier = 1;
        } else if (suffixUpper == "KB" || suffixUpper == "K") {
            multiplier = 1024ULL;
        } else if (suffixUpper == "MB" || suffixUpper == "M") {
            multiplier = 1024ULL * 1024ULL;
        } else if (suffixUpper == "GB" || suffixUpper == "G") {
            multiplier = 1024ULL * 1024ULL * 1024ULL;
        } else if (suffixUpper == "TB" || suffixUpper == "T") {
            multiplier = 1024ULL * 1024ULL * 1024ULL * 1024ULL;
        } else {
            return std::unexpected("Unknown size suffix: " + std::string(suffix));
        }
    }
    double result = value * multiplier;
    if (result > static_cast<double>(SIZE_MAX)) {
        OMNISCRIPT_UNLIKELY
        return std::unexpected("Size value too large");
    }
    return static_cast<size_t>(result);
}

TargetArch Engine::parseTargetArch(std::string_view arch) noexcept {
    auto it = ArgumentParser::archMap.find(arch);
    if (it != ArgumentParser::archMap.end()) {
        OMNISCRIPT_LIKELY
        return it->second;
    }
    console.reportWarning("Unknown architecture '" + std::string(arch) + "', using auto-detection", FileSpan{});
    return TargetArch::Auto;
}

TargetOS Engine::parseTargetOS(std::string_view os) noexcept {
    auto it = ArgumentParser::osMap.find(os);
    if (it != ArgumentParser::osMap.end()) {
        OMNISCRIPT_LIKELY
        return it->second;
    }
    console.reportWarning("Unknown operating system '" + std::string(os) + "', using auto-detection", FileSpan{});
    return TargetOS::Auto;
}

std::pair<TargetArch, TargetOS> Engine::parseTargetTriple(std::string_view triple) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    auto parsed = TargetInfo::TargetTriple::parse(std::string(triple));
    TargetArch arch = TargetArch::Auto;
    auto archIt = ArgumentParser::archMap.find(parsed.arch);
    if (archIt != ArgumentParser::archMap.end()) {
        arch = archIt->second;
    }
    TargetOS os = TargetOS::Auto;
    auto osIt = ArgumentParser::osMap.find(parsed.os);
    if (osIt != ArgumentParser::osMap.end()) {
        os = osIt->second;
    }
    return {arch, os};
}

GCStrategy Engine::parseGCStrategy(std::string_view gc) noexcept {
    auto it = ArgumentParser::gcMap.find(gc);
    if (it != ArgumentParser::gcMap.end()) OMNISCRIPT_LIKELY {
        return it->second;
    }
    return GCStrategy::RefCounting;
}

SafetyLevel Engine::parseSafetyLevel(std::string_view safety) noexcept {
    auto it = ArgumentParser::safetyMap.find(safety);
    if (it != ArgumentParser::safetyMap.end()) {
        OMNISCRIPT_LIKELY
        return it->second;
    }
    return SafetyLevel::Standard;
}

std::expected<std::string, std::string> Engine::readSourceCode(const Config& config) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    try {
        auto filePath = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
        if (filePath == "-") {
            std::ostringstream buffer;
            buffer << std::cin.rdbuf();
            return buffer.str();
        } else {
            fs::path path(filePath);
            if (!fs::exists(path)) {
                OMNISCRIPT_UNLIKELY
                return std::unexpected("File not found: " + filePath);
            }
            auto fileSize = fs::file_size(path);
            if (fileSize == 0) {
                OMNISCRIPT_UNLIKELY 
                return std::string{};
            }
            if (fileSize < 1024 * 1024) {
                std::ifstream file(filePath, std::ios::binary);
                if (!file) {
                    OMNISCRIPT_UNLIKELY 
                    return std::unexpected("Cannot open file: " + filePath);
                }
                std::string content;
                content.reserve(fileSize);
                file.seekg(0, std::ios::end);
                content.resize(file.tellg());
                file.seekg(0, std::ios::beg);
                file.read(content.data(), content.size());
                return content;
            } else {
                std::ifstream file(filePath, std::ios::binary);
                if (!file) {
                    OMNISCRIPT_UNLIKELY 
                    return std::unexpected("Cannot open file: " + filePath);
                }
                std::ostringstream buffer;
                buffer << file.rdbuf();
                return buffer.str();
            }
        }
    } catch (const std::exception& e) {
        OMNISCRIPT_UNLIKELY
        return std::unexpected("I/O error: " + std::string(e.what()));
    }
}

void Engine::printUsage() noexcept {
    console.log("Usage: omniscript [options] <file>");
    console.log("Options:");
    console.log("  --main-source <file>     Specify main source file");
    console.log("  --source <file>          Add additional source file");
    console.log("  --enable-modules <path>  Enable module support");
    console.log("  --incremental            Enable incremental compilation");
    console.log("  --no-cache               Always recompile (JIT caching is on by default)");
    console.log("  --clear-cache            Delete cached builds (with or without a source file)");
    console.log("  --cache-dir <dir>        Set cache directory");
    console.log("  --parallel-jobs <n>      Set number of parallel jobs");
    console.log("  --profiler <type>        Enable profiling (gprof, perf)");
    console.log("  --error-log <file>       Log errors to file");
    console.log("  --max-errors <n>         Set maximum error count");
    console.log("  --debug, -d              Enable debug mode (compiler logging) written to <cwd>/.omniscript/logs, the path is printed");
    console.log("  --log-dir <dir>          Folder for the --debug log (default: OMNISCRIPT_LOG_DIR, then .omniscript/logs)");
    console.log("  --log-file <path>        Exact file for the --debug log");
    console.log("  --debug-console          With --debug, print the debug lines on the terminal instead of a file");
    console.log("  -g, --debug-info         Emit debug info (line tables, variables) for lldb / VS Code; implies -O 0 unless -O is given");
    console.log("  --watch                  Rebuild and re-run whenever a source file changes");
    console.log("  --watch-inproc           With --watch: re-run inside this process (only for programs that exit)");
    console.log("  --watch-interval <ms>    Poll interval for --watch (default 500, min 50)");
    console.log("  --watch-no-clear         Do not clear the screen between rebuilds");
    console.log("  --dry                    Check the program without running or building it");
    console.log("  --safety-check           Warn about likely mistakes: null checks, match cases, array bounds");
    console.log("  --safety-warnings        Same check; findings inside `safe` are errors (use with --diag-json)");
    console.log("  --no-bounds-warnings     With either: skip the \"might be out of bounds\" warnings");
    console.log("  --fix                    Dry run that applies the available quick fixes to your files");
    console.log("  --entry <function>       Set entry function");
    console.log("  --doc <module|file>      Print the file's /// docs as Markdown (add -o <file> to save, --html for a web page)");
    console.log("  --doc-all <root.os>      Document a whole library from its root file (add --split, --html, -o <out>)");
    console.log("  --doc-search <root.os> <query>  Find functions, types, members (add --kind <kind>, --limit <n>, --all)");
    console.log("  --doc-show <module|file> List everything documented in one file (add --kind <kind>, --all)");
    console.log("  --doc-list <root.os>     List everything documented in one Markdown file (add --kind <kind>, --all, -o <file>)");
    console.log("  --emit-staticlib         Emit a static library");
    console.log("  --emit-sharedlib         Emit a shared library");
    console.log("  --emit-assembly          Emit assembly source");
    console.log("  --emit-ir                Emit LLVM IR");
    console.log("  --execute                Execute using JIT");
    console.log("  --keep-obj               Keep intermediate object files");
    console.log("  --log-asm                Log generated assembly code");
    console.log("  --log-final-code         Log final IR code");
    console.log("  --make                   Compile AOT");
    console.log("  --native                 AOT: optimize for this machine's CPU");
    console.log("  --output, -o <file>      Set output file path");
    console.log("  --optimization-level, -O <n> Optimization level: 0-3");
    console.log("  --target <os>            Build for windows, linux, android, macos, ios or wasm");
    console.log("  --target uefi            Build a UEFI application (esp/EFI/BOOT/BOOTX64.EFI, entry efi_main; needs lld-link)");
    console.log("  --run                    With --target uefi: boot the result in QEMU (options go BEFORE the .os file)");
    console.log("  --qemu <exe>             With --run: path of qemu-system-x86_64 (default: auto-detect)");
    console.log("  --ovmf <file.fd>         With --run: UEFI firmware file (default: auto-detect)");
    console.log("  --toolchain <dir>        Toolchain folder (for --target android: the NDK root; or set ANDROID_NDK_HOME)");
    console.log("  --setup <android|linux>  Find or install the tools a target needs [--status] [--accept-licenses] [--android-sdk <dir>]");
    console.log("  --target-arch <arch>     Target architecture: x86_64, arm64, etc.");
    console.log("  --target-os <os>         Target OS: linux, windows, macos, etc.");
    console.log("  --target-triple <triple> Set target triple");
    console.log("  --list-targets           List available targets");
    console.log("  --show-host-info         Show host system info");
    console.log("  --gc <strategy>          GC strategy: none, refcounting, etc.");
    console.log("  --safety <level>         Safety level: unsafe, minimal, standard, paranoid");
    console.log("  --enable-lto             Enable Link Time Optimization");
    console.log("  --enable-pgo             Enable Profile Guided Optimization");
    console.log("  --version                Display version");
    console.log("  --help                   Display this help");
    console.log("  --verbose                Show parse tree and token stream");
    console.log("  --diag-json              Print each diagnostic as one JSON object per line (for tools)");
    console.log("  --show-metadata          Show metadata");
    console.log("Security Options:");
    console.log("  --enable-stack-protection   Enable stack protection");
    console.log("  --enable-cfi                Enable Control Flow Integrity");
    console.log("  --enable-asan               Enable AddressSanitizer");
    console.log("  --enable-msan               Enable MemorySanitizer");
    console.log("  --enable-tsan               Enable ThreadSanitizer");
    console.log("  --enable-ubsan              Enable UndefinedBehaviorSanitizer");
    console.log("  --enable-pic                Enable Position Independent Code");
    console.log("Optimization Options:");
    console.log("  --enable-vectorization      Enable vectorization");
    console.log("  --enable-inlining           Enable function inlining");
    console.log("  --enable-tail-calls         Enable tail call optimization");
    console.log("  --fast-math                 Enable fast math");
    console.log("Runtime Configuration:");
    console.log("  --heap-size <size>       Set heap size (e.g., 64MB)");
    console.log("  --stack-size <size>      Set stack size (e.g., 8MB)");
    console.log("  --enable-parallel-gc     Enable parallel GC");
    console.log("  --enable-concurrent-gc   Enable concurrent GC");
    console.log("  --format <files|dirs...> Format .os files (prints to stdout; add --write or --check)");
    console.log("  --format-all <root.os>   Format every project file reachable via include/import");
    console.log("  --check / --write        Exit 1 if a file would change / apply the changes");
    console.log("  --generics <keep|leading|trailing>  Move generic params of top-level functions");
}

void Engine::listTargets() noexcept {
    console.log("Available Target Architectures:");
    console.log("  x86_64  - 64-bit x86 (Intel/AMD)");
    console.log("  arm64   - 64-bit ARM (Apple Silicon, etc.)");
    console.log("  x86_32  - 32-bit x86");
    console.log("  arm32   - 32-bit ARM");
    console.log("  riscv64 - 64-bit RISC-V");
    console.log("  wasm32  - 32-bit WebAssembly");
    console.log("  wasm64  - 64-bit WebAssembly");
    console.log("  auto    - Auto-detect (default)");
    console.log("");
    console.log("Available Target Operating Systems:");
    console.log("  linux   - Linux");
    console.log("  windows - Windows");
    console.log("  macos   - macOS");
    console.log("  freebsd - FreeBSD");
    console.log("  android - Android");
    console.log("  ios     - iOS");
    console.log("  wasm    - WebAssembly");
    console.log("  auto    - Auto-detect (default)");
}

void Engine::printVersion() noexcept {
    console.log(std::string("Omniscript version ") + std::string(VERSION));
}

void Engine::resolveTargetConfiguration(Config& config) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    if (config.targetArch == TargetArch::Auto) {
        config.targetArch = TargetInfo::detectHostArchitecture();
        DEBUG_LOG("Auto-detected target architecture: " + TargetInfo::getArchitectureName(config.targetArch));
    }
    if (config.targetOS == TargetOS::Auto) {
        config.targetOS = TargetInfo::detectHostOS();
        DEBUG_LOG("Auto-detected target OS: " + TargetInfo::getOSName(config.targetOS));
    }
}

void Engine::setDefaultOutputPath(Config& config) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    if (config.outputPath.empty() || config.outputPath == "a.out") {
        fs::path inputPath(config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile);
        std::string baseName = inputPath.stem().string();
        std::string extension;
        switch (config.aot.outputFormat) {
            case OutputFormat::Executable:
                extension = config.getExecutableExtension();
                break;
            case OutputFormat::SharedLib:
                extension = config.getSharedLibExtension();
                break;
            case OutputFormat::StaticLib:
                extension = config.getStaticLibExtension();
                break;
            case OutputFormat::Assembly:
                extension = ".s";
                break;
            case OutputFormat::LLVM_IR:
                extension = ".ll";
                break;
            case OutputFormat::ObjectFile:
                extension = config.getObjectFileExtension();
                break;
            case OutputFormat::Bitcode:
                extension = ".bc";
                break;
            case OutputFormat::WebAssembly:
                extension = ".wasm";
                break;
        }
        // Next to the source file, not the folder the compiler was launched from
        // (stdin has no folder, so that case stays in the current directory).
        const std::string srcName = inputPath.string();
        fs::path outDir = (srcName.empty() || srcName == "-") ? fs::path() : inputPath.parent_path();
        config.outputPath = (outDir / (baseName + extension)).generic_string();
        DEBUG_LOG("Default output path set to: " + config.outputPath);
    }
}

void Engine::printConfigDebugInfo(const Config& config) noexcept {
    DEBUG_LOG("=== Configuration Debug Info ===");
    DEBUG_LOG("File: " + config.filePath);
    DEBUG_LOG("Mode: " + std::to_string(static_cast<int>(config.mode)));
    DEBUG_LOG("Entry: " + config.entry);
    DEBUG_LOG("Output Path: " + config.outputPath);
    DEBUG_LOG("Optimization Level: " + std::to_string(config.optimization.level));
    DEBUG_LOG("Debug Mode: " + std::string(config.diagnostics.debugMode ? "true" : "false"));
    DEBUG_LOG("Target Summary: " + config.getTargetSummary());
    DEBUG_LOG("Cross Compilation: " + std::string(config.isCrossCompilation() ? "yes" : "no"));
}

size_t Engine::getCurrentMemoryUsage() noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
#ifdef __linux__
    struct mallinfo mi = mallinfo();
    return mi.uordblks;
#elif _WIN32
    PROCESS_MEMORY_COUNTERS pmc;
    if (GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof(pmc))) {
        return pmc.WorkingSetSize;
    }
#elif __APPLE__
    struct mach_task_basic_info info;
    mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
    if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO, 
                  reinterpret_cast<task_info_t>(&info), &count) == KERN_SUCCESS) {
        return info.resident_size;
    }
#endif
    return 0;
}

void Engine::trackResourceUsage(ExecutionStats& stats) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    stats.memoryUsage = getCurrentMemoryUsage();
}

std::string Engine::formatError(ParseResult result, std::string_view context) noexcept {
    switch (result) {
        case ParseResult::Success: return "No error";
        case ParseResult::InvalidArgument: return "Invalid argument: " + std::string(context);
        case ParseResult::MissingValue: return "Missing value for argument: " + std::string(context);
        case ParseResult::InvalidValue: return "Invalid value for argument: " + std::string(context);
        case ParseResult::ConfigurationError: return "Configuration error: " + std::string(context);
        case ParseResult::FileAccessError: return "File access error: " + std::string(context);
        case ParseResult::ResourceLimitExceeded: return "Resource limit exceeded: " + std::string(context);
        default: return "Unknown error: " + std::string(context);
    }
}

void Engine::handleCriticalError(std::string_view error) noexcept {
    console.reportError(Console::RUNTIME_ERROR, std::string(error), FileSpan{});
    std::exit(1);
}

Engine::ParseResult Engine::handleDebugArgs(Config& config, std::span<char*>& args) noexcept {
    config.diagnostics.debugMode = true;
    console.enableDebug();
    return ParseResult::Success;
}

Engine::ParseResult Engine::handleTargetArgs(Config& config, std::span<char*>& args) noexcept {
    if (args.empty()) return ParseResult::MissingValue;
    if (args[0] == "--target-arch") {
        config.targetArch = parseTargetArch(args[0]);
        args = args.subspan(1);
    } else if (args[0] == "--target-os") {
        config.targetOS = parseTargetOS(args[0]);
        args = args.subspan(1);
    } else if (args[0] == "--target-triple") {
        auto [arch, os] = parseTargetTriple(args[0]);
        config.targetArch = arch;
        config.targetOS = os;
        args = args.subspan(1);
    }
    return ParseResult::Success;
}

Engine::ParseResult Engine::handleOptimizationArgs(Config& config, std::span<char*>& args) noexcept {
    if (args[0] == "--optimization-level" || args[0] == "-O") {
        if (args.size() < 2) return ParseResult::MissingValue;
        try {
            config.optimization.level = std::stoi(args[1]);
            args = args.subspan(2);
        } catch (...) {
            return ParseResult::InvalidValue;
        }
    } else if (args[0] == "--enable-lto") {
        config.aot.lto.enabled = true;
    } else if (args[0] == "--enable-pgo") {
        config.optimization.pgo.enabled = true;
    } else if (args[0] == "--enable-vectorization") {
        config.optimization.enableVectorization = true;
    } else if (args[0] == "--enable-inlining") {
        config.optimization.enableFunctionInlining = true;
    } else if (args[0] == "--enable-tail-calls") {
        config.optimization.enableTailCallOptimization = true;
    } else if (args[0] == "--fast-math") {
        config.optimization.fastMath = true;
    }
    return ParseResult::Success;
}

Engine::ParseResult Engine::handleRuntimeArgs(Config& config, std::span<char*>& args) noexcept {
    if (args.empty()) return ParseResult::MissingValue;
    if (args[0] == "--gc") {
        config.runtime.gcStrategy = parseGCStrategy(args[0]);
        args = args.subspan(1);
    } else if (args[0] == "--heap-size") {
        auto sizeResult = parseSizeString(args[0]);
        if (!sizeResult) return ParseResult::InvalidValue;
        config.runtime.heapSize = *sizeResult;
        args = args.subspan(1);
    } else if (args[0] == "--stack-size") {
        auto sizeResult = parseSizeString(args[0]);
        if (!sizeResult) return ParseResult::InvalidValue;
        config.runtime.stackSize = *sizeResult;
        args = args.subspan(1);
    }
    return ParseResult::Success;
}

Engine::ParseResult Engine::handleSecurityArgs(Config& config, std::span<char*>& args) noexcept {
    if (args[0] == "--safety") {
        if (args.size() < 2) return ParseResult::MissingValue;
        config.runtime.safetyLevel = parseSafetyLevel(args[1]);
        args = args.subspan(2);
    } else if (args[0] == "--enable-stack-protection") {
        config.security.enableStackProtection = true;
    } else if (args[0] == "--enable-cfi") {
        config.security.enableControlFlowIntegrity = true;
    } else if (args[0] == "--enable-asan") {
        config.security.enableAddressSanitizer = true;
    } else if (args[0] == "--enable-msan") {
        config.security.enableMemorySanitizer = true;
    } else if (args[0] == "--enable-tsan") {
        config.security.enableThreadSanitizer = true;
    } else if (args[0] == "--enable-ubsan") {
        config.security.enableUndefinedBehaviorSanitizer = true;
    } else if (args[0] == "--enable-pic") {
        config.security.enablePositionIndependentCode = true;
    }
    return ParseResult::Success;
}

Engine::ParseResult Engine::handleLinkingArgs(Config& config, std::span<char*>& args) noexcept {
    config.mode = CompileMode::AOT;
    if (args[0] == "--emit-staticlib") {
        config.aot.outputFormat = OutputFormat::StaticLib;
    } else if (args[0] == "--emit-sharedlib") {
        config.aot.outputFormat = OutputFormat::SharedLib;
    } else if (args[0] == "--emit-assembly") {
        config.aot.outputFormat = OutputFormat::Assembly;
    } else if (args[0] == "--emit-ir") {
        config.aot.outputFormat = OutputFormat::LLVM_IR;
    } else if (args[0] == "--emit-object") {
        config.aot.outputFormat = OutputFormat::ObjectFile;
    } else if (args[0] == "--emit-bitcode") {
        config.aot.outputFormat = OutputFormat::Bitcode;
    } else if (args[0] == "--emit-wasm") {
        config.aot.outputFormat = OutputFormat::WebAssembly;
    }
    return ParseResult::Success;
}

} // namespace Omniscript