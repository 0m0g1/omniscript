#include "EngineInternal.h"

namespace Omniscript {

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
        } else if (arg == "--package") {
            if (i + 1 >= argc) return std::unexpected("--package needs an application id, e.g. com.example.app.");
            config.androidPackage = argv[++i];
        } else if (arg == "--app-name") {
            if (i + 1 >= argc) return std::unexpected("--app-name needs the label to show under the app icon.");
            config.androidAppName = argv[++i];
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
                "--run", "--qemu", "--ovmf", "--package", "--app-name",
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

    // Android: one command builds the APK. An explicit shared-library request keeps the old behaviour.
    if (config.androidApk) {
        const std::string out = config.outputPath;
        const bool wantsLib = hasFlag(argc, argv, "--emit-sharedlib") || out.ends_with(".so");
        if (wantsLib) config.androidApk = false;
    }
    if (config.androidApk) {
        const std::string src = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
        const fs::path srcPath = (src.empty() || src == "-") ? fs::path("main.os") : fs::path(src);
        const fs::path base = srcPath.parent_path();
        std::string stem = srcPath.stem().string();
        if (stem.empty()) stem = "app";
        if (config.androidAppName.empty()) config.androidAppName = stem;
        if (config.androidPackage.empty()) {
            std::string id;
            for (char c : stem) id += (std::isalnum(static_cast<unsigned char>(c)) ? static_cast<char>(std::tolower(static_cast<unsigned char>(c))) : '_');
            if (id.empty() || std::isdigit(static_cast<unsigned char>(id[0]))) id = "app" + id;
            config.androidPackage = "com.omniscript." + id;
        }
        if (config.outputPath.empty() || config.outputPath == "a.out")
            config.outputPath = (base / "build" / "android" / (stem + ".apk")).generic_string();
        // The compiler writes the library here; packageAndroidApk() wraps it into the APK at outputPath.
        config.androidLib = (fs::path(config.outputPath).parent_path() / "staging" / "lib" / "arm64-v8a" / "libmain.so").generic_string();
    }
    if (config.runAfterBuild && !config.uefi && !config.androidApk) {
        return std::unexpected("--run works with --target uefi (boots in QEMU) and --target android (installs on a connected phone). Example: osengine --target android --run main.os");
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

    // Checking a file from a std platform overlay (the editor does this when it is opened) checks it for
    // that platform: standard/1/platform/linux/... is not Windows code, whatever the host is.
    if (config.isDryRun() && config.targetOS == TargetOS::Auto) {
        std::string path = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
        std::replace(path.begin(), path.end(), '\\', '/');
        if      (path.find("/platform/linux/")   != std::string::npos) config.targetOS = TargetOS::Linux;
        else if (path.find("/platform/android/") != std::string::npos) config.targetOS = TargetOS::Android;
        else if (path.find("/platform/macos/")   != std::string::npos) config.targetOS = TargetOS::MacOS;
    }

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

}
