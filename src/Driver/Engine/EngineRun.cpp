#include "EngineInternal.h"

namespace Omniscript {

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

std::expected<Engine::ExecutionStats, std::string>
Engine::runImpl(const Config& config) noexcept {
    OMNISCRIPT_PROFILE_FUNCTION();
    currentStats_ = {};
    perf::ScopedTimer totalTimer(currentStats_.totalTime);

    // On unless --no-cache. JIT: run the saved object. AOT: keep the existing output.
    const bool aotCache = config.mode == CompileMode::AOT && config.multiTargets.empty() &&
        !config.diagnostics.logAsm && !config.androidApk;   // an APK is packaged and installed on every run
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
    bool androidGlueImported = false;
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
        if (sourceResult->find("standard/1/App.os") != std::string::npos) androidGlueImported = true;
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
    // Android apps need the NativeActivity glue (it exports ANativeActivity_onCreate), so an APK build imports it
    // by itself and the program does not need its own `import "standard/1/App.os"` line.
    if (config.androidApk && !androidGlueImported) {
        const std::string glueSource = "module AndroidGlue = import \"standard/1/App.os\";\n";
        Lexer glueLexer(glueSource, "<android-glue>");
        Parser glueParser(glueLexer);
        auto glue = glueParser.parse();
        statements.insert(statements.begin(), glue.begin(), glue.end());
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
        Config buildConfig = config;
        if (config.androidApk) buildConfig.outputPath = config.androidLib;   // the .so; packageAndroidApk() makes the APK
        auto compileResult = config.parallelJobs > 1 ? 
            compiler.compileParallel(statements, buildConfig, config.parallelJobs) :
            compiler.compile(statements, buildConfig, 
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
        if (config.androidApk) {
            if (const std::string apkError = packageAndroidApk(config); !apkError.empty()) {
                currentStats_.result = ParseResult::ConfigurationError;
                return std::unexpected(apkError);
            }
        } else if (config.runAfterBuild) {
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

}
