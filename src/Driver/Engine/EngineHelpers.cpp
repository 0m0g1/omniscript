#include "EngineInternal.h"

namespace Omniscript {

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
    console.log("  --target android         Build a signed debug APK (build/android/<name>.apk); needs the Android tools, see --setup android");
    console.log("  --run                    With --target uefi: boot in QEMU. With --target android: install on the phone and start it (options go BEFORE the .os file)");
    console.log("  --package <id>           Android: application id (default com.omniscript.<file name>)");
    console.log("  --app-name <label>       Android: name shown under the app icon (default: the file name)");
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

}
