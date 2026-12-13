#include "EngineInternal.h"

namespace Omniscript {
// Shared by all Engine/*.cpp (were file-local when this was one Engine.cpp).
bool g_noCache = false;               // set by --no-cache
DebugLogOptions g_debugLog;           // --debug log file settings
}

namespace Omniscript {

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
            config.androidApk = true;   // dropped again in parseArgs when -o names a .so or --emit-sharedlib is given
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

}
