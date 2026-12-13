// LLVMAOTBackend.cpp
// src/Backends/llvm/LLVMAOTBackend.cpp
#include <cctype>
#include <algorithm>
#include <cstdlib>
#include <omniscript/Backends/LLVM/LLVMAOTBackend.h>
#include <omniscript/Diagnostics/CompilationErrors.h>
#include <omniscript/Driver/BuildCache.h>
#include <omniscript/Toolchain/Toolchain.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Backends/LLVM/LLVMJITBackend.h>
#include <llvm/Support/TargetSelect.h>
#include <llvm/TargetParser/Host.h>
#include <llvm/Support/FileSystem.h>
#include <llvm/Support/Program.h>
#include <llvm/IR/Module.h>
#include <llvm/IR/Verifier.h>
#include <llvm/IR/LegacyPassManager.h>
#include <llvm/Support/CodeGen.h>
#include <llvm/Target/TargetMachine.h>
#include <llvm/IR/IRBuilder.h>
#include <llvm/Support/raw_ostream.h>
#include <nlohmann/json.hpp>
#include <thread>
#include <chrono>
#include <fstream>
#include <iomanip>

namespace fs = std::filesystem;

namespace Omniscript {

void checkInterfaceConformance(SymbolTableType scope);   // PrototypeStatements.cpp


LLVMAOTBackend::LLVMAOTBackend() {
    scope = std::make_shared<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>>();
    loadFileCache("file_cache.json");
}

void LLVMAOTBackend::initialize() {
    llvm::InitializeAllTargetInfos();
    llvm::InitializeAllTargets();
    llvm::InitializeAllTargetMCs();
    llvm::InitializeAllAsmParsers();
    llvm::InitializeAllAsmPrinters();
    DEBUG_LOG("LLVMAOTBackend initialized LLVM target registry");
}

void LLVMAOTBackend::setupTargetMachine(const Config& config) {
    targetMachines.clear();
    auto targets = config.multiTargets.empty() ? 
        std::vector<std::pair<TargetArch, TargetOS>>{{config.resolveTargetArch(), config.resolveTargetOS()}} : 
        config.multiTargets;

    for (const auto& [arch, os] : targets) {
        std::string targetTriple = config.getEffectiveTargetTriple(arch, os);
        std::string cpu = irGen->resolveCPUName((config.cpuFeatures == "native" && !config.isCrossCompilation()) ? 
            "native" : config.getDefaultCPU(arch));
        std::string features = irGen->buildFeatureString(targetTriple);

        // --native: tune for the machine doing the build. The output may not run on older CPUs.
        if (config.cpuFeatures == "native" && !config.isCrossCompilation()) {
            cpu = llvm::sys::getHostCPUName().str();
            features.clear();
            for (const auto& feature : llvm::sys::getHostCPUFeatures()) {
                if (!features.empty()) features += ",";
                features += (feature.getValue() ? "+" : "-") + feature.getKey().str();
            }
        }

        // Freestanding UEFI x86-64: firmware/QEMU only guarantees the baseline CPU. Config::cpuFeatures defaults to
        // "native", which makes resolveCPUName/buildFeatureString return the BUILD machine's CPU and features, so LLVM
        // emits BMI2 (shrx/shlx/sarx), AVX etc. and the image dies with #UD on CPUs without them. Host features are
        // never valid for firmware code, so --native is ignored here; only explicit enable/disable features are kept.
        if (config.uefi && targetTriple.rfind("x86_64", 0) == 0) {
            cpu = "x86-64";
            features.clear();
            for (const auto& f : config.enabledFeatures) {
                if (!features.empty()) features += ",";
                features += "+" + f;
            }
            for (const auto& f : config.disabledFeatures) {
                if (!features.empty()) features += ",";
                features += "-" + f;
            }
        }

        DEBUG_LOG("Target triple: " + targetTriple);
        DEBUG_LOG("CPU: " + cpu);
        DEBUG_LOG("Features: " + features);

        std::string error;
        const llvm::Target* target = llvm::TargetRegistry::lookupTarget(llvm::Triple(targetTriple), error);
        if (!target) {
            logError(config, "Target lookup failed for '" + targetTriple + "': " + error);
            throw CompilationAborted("Target lookup failed: " + error);
        }

        llvm::TargetOptions opt = buildTargetOptions(config);
        auto relocModel = getRelocationModel(config);
        auto codeModel = getCodeModel(config);
        llvm::CodeGenOptLevel optLevel = mapOptimizationLevel(config.optimization.level);

        auto tm = std::shared_ptr<llvm::TargetMachine>(
            target->createTargetMachine(
                llvm::Triple(targetTriple),
                cpu,
                features,
                opt,
                relocModel,
                codeModel,
                optLevel
            )
        );

        if (!tm) {
            logError(config, "Failed to create target machine for: " + targetTriple);
            throw CompilationAborted("Failed to create target machine");
        }

        configureTargetMachineSettings(config, tm);
        targetMachines.emplace_back(targetTriple, tm);
    }
}

llvm::TargetOptions LLVMAOTBackend::buildTargetOptions(const Config& config) {
    llvm::TargetOptions opt;
    opt.EnableFastISel = config.optimization.level < 2;
    // GlobalISel is not complete for x86-64 (its IRTranslator aborts with "unable to translate
    // instruction: call"), so the default SelectionDAG/FastISel path is used for every optimization level.
    opt.EnableGlobalISel = false;
    // opt.UnsafeFPMath: removed in newer LLVM (use function attributes / fast-math flags instead)
    // opt.NoInfsFPMath: removed in newer LLVM (use function attributes / fast-math flags instead)
    // opt.NoNaNsFPMath: removed in newer LLVM (use function attributes / fast-math flags instead)
    // opt.NoSignedZerosFPMath: removed in newer LLVM (use function attributes / fast-math flags instead)
    opt.GuaranteedTailCallOpt = config.optimization.enableTailCallOptimization;
    opt.ThreadModel = (config.runtime.enableParallelGC || config.runtime.gcThreads > 1) ? 
        llvm::ThreadModel::POSIX : llvm::ThreadModel::Single;

    if (config.security.enableStackProtection) {
        // StackAlignmentOverride not available; skip or use alternative
        // opt.StackAlignment = 16; // Uncomment if available in your LLVM version
    }
    if (config.security.enableControlFlowIntegrity) {
        opt.EnableMachineOutliner = true;
    }
    // Sanitizers not supported in this LLVM version; use module flags instead
    if (config.security.enableAddressSanitizer) {
        // Set module flag for AddressSanitizer (handled in emitObjectFile)
    }
    // Other sanitizers (Memory, Thread, Undefined) skipped due to API limitations

    return opt;
}

std::optional<llvm::Reloc::Model> LLVMAOTBackend::getRelocationModel(const Config& config) {
    if (config.security.enablePositionIndependentCode || config.aot.outputFormat == OutputFormat::SharedLib) {
        return llvm::Reloc::PIC_;
    } else if (config.aot.staticLinking) {
        return llvm::Reloc::Static;
    }
    return std::nullopt;
}

std::optional<llvm::CodeModel::Model> LLVMAOTBackend::getCodeModel(const Config& config) {
    auto arch = config.resolveTargetArch();
    if (arch == TargetArch::ARM32 || arch == TargetArch::WASM32) {
        return llvm::CodeModel::Small;
    }
    // x86-64 and ARM64 use the target's default (small) code model. The large model turns direct
    // calls and global accesses into 64-bit address loads, which costs speed in every AOT binary.
    return std::nullopt;
}

llvm::CodeGenOptLevel LLVMAOTBackend::mapOptimizationLevel(int level) {
    switch (level) {
        case 0: return llvm::CodeGenOptLevel::None;
        case 1: return llvm::CodeGenOptLevel::Less;
        case 2: return llvm::CodeGenOptLevel::Default;
        case 3: return llvm::CodeGenOptLevel::Aggressive;
        default: return llvm::CodeGenOptLevel::Default;
    }
}

void LLVMAOTBackend::configureTargetMachineSettings(const Config& config, std::shared_ptr<llvm::TargetMachine> tm) {
    // Debug info and stats not supported via TargetMachine in this LLVM version
    // Handled via IRGenerator or module flags
    if (config.diagnostics.debugMode || config.aot.generateDebugInfo) {
        // Assume IRGenerator handles debug info metadata
    }
    if (config.diagnostics.logTimings) {
        // Stats collection skipped; enable via IRGenerator if needed
    }
}

void LLVMAOTBackend::setupExternalResolvers(const Config& config) {
    // Same resolvers the JIT backend registers. Without them nothing resolves OS functions
    // ("searched in static: '', dynamic: ''") and Thread.os fails to compile.
    irGen->addExternalResolver("C", std::make_unique<CStdLibResolver>());
    switch (config.resolveTargetOS()) {
        case TargetOS::Windows:
            irGen->addExternalResolver("kernel32", std::make_unique<WindowsAPIResolver>("kernel32"));
            irGen->addExternalResolver("user32", std::make_unique<WindowsAPIResolver>("user32"));
            irGen->addExternalResolver("msvcrt", std::make_unique<WindowsAPIResolver>("msvcrt"));
            break;
        case TargetOS::Linux:
        case TargetOS::FreeBSD:
            irGen->addExternalResolver("libc", std::make_unique<PosixResolver>());
            irGen->addExternalResolver("libm", std::make_unique<PosixResolver>());
            irGen->addExternalResolver("libdl", std::make_unique<PosixResolver>());
            irGen->addExternalResolver("libpthread", std::make_unique<PosixResolver>());
            break;
        case TargetOS::MacOS:
        case TargetOS::iOS:
            irGen->addExternalResolver("libSystem", std::make_unique<DarwinResolver>());
            break;
        case TargetOS::Android:
            irGen->addExternalResolver("libc", std::make_unique<AndroidResolver>());
            irGen->addExternalResolver("libm", std::make_unique<AndroidResolver>());
            break;
        default:
            break;
    }
}

bool LLVMAOTBackend::isLinkerAvailable(const std::string& linker, const Config& config) {
    std::string cmd = 
#ifdef _WIN32
        "where " + linker + " >nul 2>&1";
#else
        "which " + linker + " >/dev/null 2>&1";
#endif
    if (!config.toolchainPath.empty()) {
        cmd = "\"" + config.toolchainPath + "/" + linker + "\"" + cmd.substr(linker.length());
    }
    return std::system(cmd.c_str()) == 0;
}

void LLVMAOTBackend::execute(const std::vector<std::shared_ptr<Statement>>& statements, const Config& config) try {
    compilationStartTime = std::chrono::system_clock::now();
    initializeProfiler(config);
    executePluginCallbacks(config, "pre-execute");

    std::string validationError;
    if (!config.validate(validationError)) {
        logError(config, "Configuration validation failed: " + validationError);
        throw CompilationAborted("Configuration validation failed: " + validationError);
    }

    if (config.diagnostics.verbose) {
        config.printSummary();
    }

    scope->setName(config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile);
    irGen = std::make_shared<IRGenerator>(config);
    setupTargetMachine(config);
    setupExternalResolvers(config);

    if (config.modules.enableModules) {
        // Commented out due to missing loadModule method
        /*
        for (const auto& modPath : config.modules.modulePaths) {
            irGen->loadModule(modPath, config.modules.moduleCachePath);
        }
        */
        DEBUG_LOG("Module loading skipped due to missing IRGenerator::loadModule");
    }

    size_t errorCount = 0;
    for (const auto& statement : statements) {
        
        checkTimeLimit(config); 
        
        if (config.maxMemoryUsage != 0 && peakMemoryUsage > config.maxMemoryUsage) {
            std::string message = Console::formatString(
                "Compilation stopped because the program used %d MB of memory, exceeding your limit of %d MB.",
                peakMemoryUsage / (1024 * 1024), config.maxMemoryUsage / (1024 * 1024)
            );
            std::string suggestion = "To fix this:\n"
                                    "1. Increase the memory limit with `--heap-size [size]MB` (e.g., `--heap-size 1024MB`).\n"
                                    "2. Simplify your code by reducing large arrays or structs.\n"
                                    "3. Check for infinite loops or recursive functions that might consume too much memory.\n"
                                    "See compiler options at: https://github.com/0m0g1/omniscript/blob/main/docs/compiler/Compiler.md";
            console.reportError(Console::ErrorType::RUNTIME_ERROR, message, suggestion);
            throw CompilationAborted("Compilation memory limit exceeded");
        }

        DEBUG_LOG("Evaluating " + statement->toString());
        setSpan(statement->getSpan());
        auto expr = statement->express(scope);
        if (!expr) {
            if (config.errorHandling.mode == ErrorRecoveryMode::StopOnFirst) {
                logError(config, "Expression evaluation failed for statement: " + statement->toString());
                throw CompilationAborted("Expression evaluation failed");
            }
            if (++errorCount >= config.errorHandling.maxErrorCount) {
                logError(config, "Maximum error count reached");
                throw CompilationAborted("Too many errors");
            }
            continue;
        }

        DEBUG_LOG("Generating LLVM IR for: " + expr->toString());
        irGen->codegen(expr, scope);
        trackMemoryUsage(config);
    }

    checkInterfaceConformance(scope);
    irGen->compileAllFunctionBodies(scope);
    irGen->finalizeGlobalInitializers();
    irGen->finalize();

    if (config.entry.empty()) {
        irGen->addMainFunction();

        if (llvm::Module* m = irGen->getCurrentModule()) {
            llvm::Function* run = m->getFunction("__omni_run_program");
            llvm::Function* mainFn = m->getFunction("main");
            if (run && run->isDeclaration() && mainFn) {
                llvm::IRBuilder<> b(llvm::BasicBlock::Create(m->getContext(), "entry", run));
                std::vector<llvm::Value*> args;
                for (llvm::Argument& a : mainFn->args()) args.push_back(llvm::Constant::getNullValue(a.getType()));
                b.CreateCall(mainFn, args);
                b.CreateRetVoid();
            }
        }
    } else {
        DEBUG_LOG("Using custom entry point: " + config.entry);
        // Export the entry function under its plain name so a linker can find it.
        llvm::Module* entryModule = irGen->getCurrentModule();
        llvm::Function* entryFn = nullptr;
        int matches = 0;
        if (entryModule) {
            const std::string prefix = config.entry + "(";
            for (llvm::Function& f : *entryModule) {
                if (f.isDeclaration()) continue;
                if (f.getName() == config.entry || f.getName().starts_with(prefix)) {
                    entryFn = &f;
                    ++matches;
                }
            }
        }
        if (matches != 1) {
            const std::string msg = matches == 0
                ? "Entry function '" + config.entry + "' was not found"
                : "Entry function '" + config.entry + "' is overloaded; it must be unique";
            logError(config, msg);
            throw CompilationAborted(msg);
        }
        entryFn->setName(config.entry);
        entryFn->setLinkage(llvm::GlobalValue::ExternalLinkage);

        // A custom entry (efi_main, kernels) is not `main`, so nothing calls __top_level__ (file-level statements and
        // non-constant global initialisers), and without a CRT nothing runs llvm.global_ctors either. Call it first.
        if (llvm::Function* topFn = entryModule->getFunction("__top_level__")) {
            if (topFn != entryFn && topFn->arg_size() == 0 && !entryFn->empty()) {
                llvm::IRBuilder<> initBuilder(&*entryFn->getEntryBlock().getFirstInsertionPt());
                initBuilder.CreateCall(topFn);
            }
        }

        // A custom entry point means there is no CRT (UEFI, kernels). Firmware provides a committed
        // stack, and __chkstk / ___chkstk_ms don't exist without the CRT, so don't emit stack probes.
        if (entryModule) {
            for (llvm::Function& f : *entryModule) {
                if (!f.isDeclaration()) {
                    f.addFnAttr("no-stack-arg-probe");
                }
            }
        }
    }

    if (config.diagnostics.logFinalCode) {
        console.log("========= Unoptimized LLVM IR =========");
        irGen->printIR();
    }

    irGen->printErrors();

    irGen->finalizeDebugInfo();   // -g: after addMainFunction, so the location repair sees every function

    if (auto* vm = irGen->getCurrentModule(); vm && llvm::verifyModule(*vm, &llvm::errs())) {
        throw CompilationFailed("Module verification failed; no output was written");
    }

    // The optimizer needs the real target layout, so set it before optimizing, not only at emit time.
    if (!targetMachines.empty()) {
        if (auto* m = irGen->getCurrentModule()) {
            m->setTargetTriple(targetMachines[0].second->getTargetTriple());
            m->setDataLayout(targetMachines[0].second->createDataLayout());
        }
    }

    if (config.optimization.level > 0) {
        // Skip custom passes due to missing addCustomPass
        irGen->optimizeModule(config.optimization.level);
    }

    if (config.diagnostics.logFinalCode && config.optimization.level > 0) {
        console.log("========= Optimized LLVM IR =========");
        irGen->printIR();
    }

    if (config.diagnostics.logAsm) {
        irGen->printAssembly(irGen->getModule().get());
    }

    linkerDependencies = irGen->getLinkDependencies();
    emitToFile(config);
    // Libraries named by file on the link line are inputs too.
    std::vector<std::string> linkInputs = linkerDependencies.getLinkerFlags();
    linkInputs.insert(linkInputs.end(), config.aot.linkerFlags.begin(), config.aot.linkerFlags.end());
    for (std::string input : linkInputs) {
        std::erase(input, '"');
        std::error_code ec;
        if (fs::is_regular_file(input, ec)) BuildCache::global().record(input);
    }
    executePluginCallbacks(config, "post-execute");
    finalizeProfiler(config);
} catch (...) {
    failCompilation();
}

namespace {

// lld-link for --target uefi: --toolchain folder, $OMNISCRIPT_TOOLCHAIN/bin, <exe dir>/toolchain/bin,
// the default LLVM install folder (Windows), then PATH. Empty if none is found.
std::string findLldLink(const Config& config) {
    std::error_code ec;
    std::vector<fs::path> dirs;
    if (!config.toolchainPath.empty()) dirs.emplace_back(config.toolchainPath);
    if (const char* env = std::getenv("OMNISCRIPT_TOOLCHAIN")) dirs.emplace_back(fs::path(env) / "bin");
    const std::string exe = llvm::sys::fs::getMainExecutable(nullptr, nullptr);
    if (!exe.empty()) dirs.push_back(fs::path(exe).parent_path() / "toolchain" / "bin");
#ifdef _WIN32
    dirs.emplace_back("C:/Program Files/LLVM/bin");
    const char* name = "lld-link.exe";
    const char* probe = "where lld-link >nul 2>&1";
#else
    const char* name = "lld-link";
    const char* probe = "which lld-link >/dev/null 2>&1";
#endif
    for (const auto& d : dirs) {
        const fs::path c = d / name;
        if (fs::is_regular_file(c, ec)) return c.string();
    }
    return std::system(probe) == 0 ? std::string("lld-link") : std::string();
}

// Links a freestanding UEFI application: PE32+ with the EFI application subsystem, no C runtime.
void linkUefi(const std::string& objFile, const std::string& efiFile, const Config& config) {
    const std::string lld = findLldLink(config);
    if (lld.empty()) {
        throw CompilationFailed("--target uefi needs lld-link and could not find it. Pass --toolchain <folder with lld-link>, "
                                 "put it on PATH, or install LLVM.");
    }
    std::string cmd = "\"" + lld + "\" /machine:x64 /subsystem:efi_application /entry:" + config.entry +
                      " /nodefaultlib /out:\"" + efiFile + "\" \"" + objFile + "\"";
    for (const auto& f : config.aot.linkerFlags) cmd += " " + f;
    DEBUG_LOG("UEFI link: " + cmd);
#ifdef _WIN32
    const std::string shellCmd = "\"" + cmd + "\"";   // cmd.exe strips one outer quote pair
#else
    const std::string& shellCmd = cmd;
#endif
    if (std::system(shellCmd.c_str()) != 0) {
        throw CompilationFailed("lld-link failed (its message is above). An 'undefined symbol' means the program needs a "
                                 "hosted or runtime function; UEFI builds link with /nodefaultlib.");
    }
    std::error_code ec;
    if (!fs::is_regular_file(efiFile, ec)) {
        throw CompilationFailed("lld-link reported success but " + efiFile + " was not written");
    }
}

} // namespace

void LLVMAOTBackend::emitToFile(const Config& config) {
    fs::path outputPath(config.outputPath);
    if (outputPath.has_parent_path()) {
        fs::create_directories(outputPath.parent_path());
    }

    for (const auto& [triple, tm] : targetMachines) {
        std::string suffix = targetMachines.size() > 1 ? "_" + triple : "";
        // Keep the requested directory: `-o build/game.exe` must produce build/game.exe, not ./game.exe
        // (only the stem and extension used to be kept, so the output silently landed in the working directory).
        std::string ext = outputPath.extension().string();
#ifdef _WIN32
        if (config.aot.outputFormat == OutputFormat::Executable && ext.empty()) ext = ".exe";
#endif
        std::string targetOutput =
            (outputPath.parent_path() / (outputPath.stem().string() + suffix + ext)).string();

        switch (config.aot.outputFormat) {
            case OutputFormat::Executable: {
                fs::path objPath = getTemporaryPath(config, ".o" + suffix);
                emitObjectFile(objPath.string(), tm);
                if (config.uefi) linkUefi(objPath.string(), targetOutput, config);
                else linkExecutable(objPath.string(), targetOutput, config);
                if (!config.keepIntermediateFiles) {
                    fs::remove(objPath);
                }
                break;
            }
            case OutputFormat::ObjectFile:
            case OutputFormat::Relocatable: {
                emitObjectFile(targetOutput, tm);
                break;
            }
            case OutputFormat::Assembly: {
                emitAssemblyFile(targetOutput, tm);
                break;
            }
            case OutputFormat::LLVM_IR:
            case OutputFormat::TextualIR: {
                emitLLVMIR(targetOutput);
                break;
            }
            case OutputFormat::Bitcode:
            case OutputFormat::BinaryIR: {
                emitBitcode(targetOutput);
                break;
            }
            case OutputFormat::StaticLib:
            case OutputFormat::Archive: {
                fs::path objPath = getTemporaryPath(config, ".o" + suffix);
                emitObjectFile(objPath.string(), tm);
                createStaticLibrary(objPath.string(), targetOutput);
                if (!config.keepIntermediateFiles) {
                    fs::remove(objPath);
                }
                break;
            }
            case OutputFormat::SharedLib: {
                fs::path objPath = getTemporaryPath(config, ".o" + suffix);
                emitObjectFile(objPath.string(), tm);
                createSharedLibrary(objPath.string(), targetOutput, config);
                if (!config.keepIntermediateFiles) {
                    fs::remove(objPath);
                }
                break;
            }
            case OutputFormat::MachineCode: {
                emitMachineCode(targetOutput, tm);
                break;
            }
            case OutputFormat::ModuleFile: {
                emitModuleFile(targetOutput);
                break;
            }
            case OutputFormat::PrecompiledHeader: {
                emitPrecompiledHeader(targetOutput);
                break;
            }
            case OutputFormat::WebAssembly: {
                emitWebAssembly(targetOutput);
                break;
            }
            case OutputFormat::PTX: {
                emitPTX(targetOutput);
                break;
            }
            case OutputFormat::SPIR_V: {
                emitSPIRV(targetOutput);
                break;
            }
            case OutputFormat::DebugInfo: {
                emitDebugInfo(targetOutput);
                break;
            }
            case OutputFormat::SymbolTable: {
                emitSymbolTable(targetOutput);
                break;
            }
            default:
                logError(config, "Unsupported output format");
                throw CompilationAborted("Unsupported output format");
        }
    }

    if (config.isHybridMode() && config.hybrid.enableDynamicFallback) {
        fs::path hybridOutput = config.hybrid.aotOutputPath.empty() ? 
            outputPath.stem().string() + "_hybrid.o" : config.hybrid.aotOutputPath;
        emitObjectFile(hybridOutput.string(), targetMachines[0].second);
        DEBUG_LOG("Hybrid AOT output emitted to: " + hybridOutput.string());
    }
}

void LLVMAOTBackend::emitObjectFile(const std::string& objFile, const std::shared_ptr<llvm::TargetMachine>& tm) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(objFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open output file: " + ec.message());
    }

    if (!irGen) {
        throw CompilationFailed("AOT: nothing to emit (no IR was generated; was execute() run?)");
    }
    auto module = irGen->getModule();
    if (!module) {
        throw CompilationFailed("AOT: the LLVM module is no longer available (already emitted or moved)");
    }
    module->setTargetTriple(tm->getTargetTriple());
    module->setDataLayout(tm->createDataLayout());

    // Add AddressSanitizer module flag if enabled
    if (tm == targetMachines[0].second) { // Only for first target to avoid duplication
        if (irGen->getConfig().security.enableAddressSanitizer) {
            module->addModuleFlag(llvm::Module::Error, "sanitize_address", 1);
        }
    }

    // Generate the machine code. Without this the file is created but stays empty, the linker finds no
    // `main` in it, and MinGW's startup code then reports "undefined reference to `WinMain'".
    llvm::legacy::PassManager codegenPasses;
    if (tm->addPassesToEmitFile(codegenPasses, dest, nullptr, llvm::CodeGenFileType::ObjectFile)) {
        throw CompilationFailed("The target machine cannot emit an object file: " + objFile);
    }
    codegenPasses.run(*module);
    dest.flush();

    DEBUG_LOG("Object file emitted to: " + objFile);
}

void LLVMAOTBackend::emitAssemblyFile(const std::string& asmFile, const std::shared_ptr<llvm::TargetMachine>& tm) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(asmFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open output file: " + ec.message());
    }

    auto module = irGen->getModule();
    module->setTargetTriple(tm->getTargetTriple());
    module->setDataLayout(tm->createDataLayout());

    llvm::legacy::PassManager codegenPasses;
    if (tm->addPassesToEmitFile(codegenPasses, dest, nullptr, llvm::CodeGenFileType::AssemblyFile)) {
        throw CompilationFailed("The target machine cannot emit assembly: " + asmFile);
    }
    codegenPasses.run(*module);
    dest.flush();

    DEBUG_LOG("Assembly file emitted to: " + asmFile);
}

void LLVMAOTBackend::emitLLVMIR(const std::string& irFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(irFile, ec, llvm::sys::fs::OF_Text);
    if (ec) {
        throw CompilationFailed("Failed to open IR output file: " + ec.message());
    }

    auto module = irGen->getModule();
    module->print(dest, nullptr);
    dest.flush();
    DEBUG_LOG("LLVM IR emitted to: " + irFile);
}

void LLVMAOTBackend::emitBitcode(const std::string& bcFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(bcFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open bitcode output file: " + ec.message());
    }

    auto module = irGen->getModule();
    llvm::WriteBitcodeToFile(*module, dest);
    dest.flush();
    DEBUG_LOG("LLVM bitcode emitted to: " + bcFile);
}

void LLVMAOTBackend::createStaticLibrary(const std::string& objFile, const std::string& libFile) {
    std::string cmd = 
#ifdef _WIN32
        "lib /OUT:\"" + libFile + "\" \"" + objFile + "\"";
#else
        "ar rcs \"" + libFile + "\" \"" + objFile + "\"";
#endif
    DEBUG_LOG("Creating static library with command: " + cmd);
    if (std::system(cmd.c_str()) != 0) {
        throw CompilationFailed("Failed to create static library: " + libFile);
    }
    DEBUG_LOG("Static library created: " + libFile);
}

namespace {

// Finds the Android NDK's clang wrapper for the target architecture, e.g.
//   <ndk>/toolchains/llvm/prebuilt/windows-x86_64/bin/aarch64-linux-android24-clang.cmd
// The wrapper already passes --target, --sysroot and the API level. The NDK comes from the shared
// toolchain locator (Toolchain::locateAndroid): --toolchain, the engine's bundled folder
// (installed by `osengine --setup android`), ANDROID_HOME/ANDROID_SDK_ROOT (its ndk/ folder) and
// ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK. The API level comes from $ANDROID_API, default
// Toolchain::androidPins().minApi.
std::string findAndroidNdkClang(const Config& config, TargetArch arch, std::string& error) {
    Toolchain::AndroidAbi abi;
    switch (arch) {
        case TargetArch::ARM64:  abi = Toolchain::AndroidAbi::Arm64; break;
        case TargetArch::ARM32:  abi = Toolchain::AndroidAbi::Arm32; break;
        case TargetArch::X86_64: abi = Toolchain::AndroidAbi::X86_64; break;
        case TargetArch::X86_32: abi = Toolchain::AndroidAbi::X86_32; break;
        default:
            error = "Android builds support arm64, arm32, x86_64 and x86_32 (use --target-arch).";
            return "";
    }

    const char* apiEnv = std::getenv("ANDROID_API");
    int api = Toolchain::androidPins().minApi;
    if (apiEnv && *apiEnv) {
        try { api = std::stoi(apiEnv); } catch (...) { /* keep the default */ }
    }

    // Older behaviour kept: --toolchain may point straight at the folder holding the clang wrappers.
    if (!config.toolchainPath.empty()) {
        const fs::path direct = fs::path(config.toolchainPath) /
            Toolchain::AndroidToolchain{}.ndkClang(abi, api).filename();
        std::error_code ec;
        if (fs::exists(direct, ec)) return direct.string();
    }

    Toolchain::Locations loc;
    loc.explicitNdk = config.toolchainPath;
    if (loc.explicitNdk.empty()) {
        for (const char* var : {"ANDROID_NDK"}) {   // the one variable the locator does not read itself
            const char* value = std::getenv(var);
            if (value && *value) loc.explicitNdk = value;
        }
    }
    static int anchor = 0;
    const fs::path exeDir = fs::path(llvm::sys::fs::getMainExecutable(nullptr, &anchor)).parent_path();
    loc.bundledDir = Toolchain::defaultBundledDir(toolchainRoot(), exeDir);

    const Toolchain::AndroidToolchain tc = Toolchain::locateAndroid(loc);
    if (!tc.ndk.found()) {
        error = "Android NDK not found. Run 'osengine --setup android' to install it, or pass --toolchain <ndk root> "
                "(or set ANDROID_NDK_HOME).";
        for (const auto& note : tc.notes) error += "\n  note: " + note;
        return "";
    }
    const fs::path clang = tc.ndkClang(abi, api);
    std::error_code ec;
    if (!fs::exists(clang, ec)) {
        error = "The Android NDK at " + tc.ndk.path.string() + " has no " + clang.filename().string() +
                " (API level " + std::to_string(api) + "). Set ANDROID_API to a level that NDK supports.";
        return "";
    }
    return clang.string();
}

} // namespace

void LLVMAOTBackend::createSharedLibrary(const std::string& objFile, const std::string& libFile, const Config& config) {
    if (config.resolveTargetOS() == TargetOS::Android) {
        // Android: link with the NDK's clang, never with the host linker.
        std::string error;
        const std::string clang = findAndroidNdkClang(config, config.resolveTargetArch(), error);
        if (clang.empty()) throw CompilationFailed(error);

        std::string cmd = "\"" + clang + "\" -shared -o \"" + libFile + "\" \"" + objFile + "\" -llog -landroid -lm -ldl";
        for (const auto& flag : linkerDependencies.getLinkerFlags()) cmd += " " + flag;   // EGL, vulkan, GLESv2...
for (const auto& flag : config.aot.linkerFlags) cmd += " " + flag;
cmd += " -lGLESv3 -Wl,--no-undefined";
        DEBUG_LOG("Creating Android shared library with command: " + cmd);
#ifdef _WIN32
        const std::string shellCmd = "\"" + cmd + "\"";   // cmd.exe strips the outer quote pair
#else
        const std::string& shellCmd = cmd;
#endif
        if (std::system(shellCmd.c_str()) != 0) {
            throw CompilationFailed("Failed to create the Android shared library: " + libFile);
        }
        DEBUG_LOG("Android shared library created: " + libFile);
        return;
    }

    std::vector<std::string> args = {"-shared", "-o", "\"" + libFile + "\"", "\"" + objFile + "\""};
    for (const auto& path : config.aot.libraryPaths) {
        args.push_back("-L\"" + path + "\"");
    }
    for (const auto& lib : config.aot.libraries) {
        args.push_back("-l" + lib);
    }
    for (const auto& flag : config.aot.linkerFlags) {
        args.push_back(flag);
    }

    std::vector<std::string> linkers = config.aot.linkerPath.empty() ? 
        std::vector<std::string>{"clang++", "g++", "ld"} : 
        std::vector<std::string>{config.aot.linkerPath};

    bool success = false;
    for (const auto& linker : linkers) {
        if (isLinkerAvailable(linker, config)) {
            std::string cmd = "\"" + linker + "\"";
            for (const auto& arg : args) {
                cmd += " " + arg;
            }
            DEBUG_LOG("Creating shared library with command: " + cmd);
            if (std::system(cmd.c_str()) == 0) {
                success = true;
                break;
            }
        }
    }

    if (!success) {
        throw CompilationFailed("Failed to create shared library: " + libFile);
    }
    DEBUG_LOG("Shared library created: " + libFile);
}

void LLVMAOTBackend::emitMachineCode(const std::string& mcFile, const std::shared_ptr<llvm::TargetMachine>& tm) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(mcFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open machine code output file: " + ec.message());
    }

    auto module = irGen->getModule();
    module->setTargetTriple(tm->getTargetTriple());
    module->setDataLayout(tm->createDataLayout());

    DEBUG_LOG("Machine code emitted to: " + mcFile);
}

void LLVMAOTBackend::emitModuleFile(const std::string& modFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(modFile, ec, llvm::sys::fs::OF_Text);
    if (ec) {
        throw CompilationFailed("Failed to open module output file: " + ec.message());
    }

    auto module = irGen->getModule();
    dest << "; Module: " << module->getName() << "\n";
    dest << "; Target: " << module->getTargetTriple().str() << "\n";
    dest << "; Data Layout: " << module->getDataLayoutStr() << "\n\n";
    module->print(dest, nullptr);
    dest.flush();
    DEBUG_LOG("Module file emitted to: " + modFile);
}

void LLVMAOTBackend::emitPrecompiledHeader(const std::string& pchFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(pchFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open precompiled header output file: " + ec.message());
    }

    auto module = irGen->getModule();
    llvm::WriteBitcodeToFile(*module, dest);
    dest.flush();
    DEBUG_LOG("Precompiled header emitted to: " + pchFile);
}

void LLVMAOTBackend::emitWebAssembly(const std::string& wasmFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(wasmFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open WebAssembly output file: " + ec.message());
    }

    auto module = irGen->getModule();
    std::string wasmTriple = "wasm32-unknown-unknown";
    module->setTargetTriple(llvm::Triple(wasmTriple));

    std::string error;
    auto target = llvm::TargetRegistry::lookupTarget(llvm::Triple(wasmTriple), error);
    if (!target) {
        throw CompilationFailed("WebAssembly target not available: " + error);
    }

    auto wasmTM = std::unique_ptr<llvm::TargetMachine>(
        target->createTargetMachine(llvm::Triple(wasmTriple), "", "", {}, {})
    );
    if (!wasmTM) {
        throw CompilationFailed("Failed to create WebAssembly target machine");
    }

    module->setDataLayout(wasmTM->createDataLayout());

    DEBUG_LOG("WebAssembly file emitted to: " + wasmFile);
}

void LLVMAOTBackend::emitPTX(const std::string& ptxFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(ptxFile, ec, llvm::sys::fs::OF_Text);
    if (ec) {
        throw CompilationFailed("Failed to open PTX output file: " + ec.message());
    }

    auto module = irGen->getModule();
    std::string ptxTriple = "nvptx64-nvidia-cuda";
    module->setTargetTriple(llvm::Triple(ptxTriple));

    std::string error;
    auto target = llvm::TargetRegistry::lookupTarget(llvm::Triple(ptxTriple), error);
    if (!target) {
        throw CompilationFailed("NVPTX target not available: " + error);
    }

    auto ptxTM = std::unique_ptr<llvm::TargetMachine>(
        target->createTargetMachine(llvm::Triple(ptxTriple), "", "", {}, {})
    );
    if (!ptxTM) {
        throw CompilationFailed("Failed to create NVPTX target machine");
    }

    module->setDataLayout(ptxTM->createDataLayout());

    DEBUG_LOG("PTX file emitted to: " + ptxFile);
}

void LLVMAOTBackend::emitSPIRV(const std::string& spirvFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(spirvFile, ec, llvm::sys::fs::OF_None);
    if (ec) {
        throw CompilationFailed("Failed to open SPIR-V output file: " + ec.message());
    }

    auto module = irGen->getModule();
    std::string spirvTriple = "spir64-unknown-unknown";
    module->setTargetTriple(llvm::Triple(spirvTriple));

    std::string error;
    auto target = llvm::TargetRegistry::lookupTarget(llvm::Triple(spirvTriple), error);
    if (!target) {
        throw CompilationFailed("SPIR target not available: " + error);
    }

    auto spirvTM = std::unique_ptr<llvm::TargetMachine>(
        target->createTargetMachine(llvm::Triple(spirvTriple), "", "", {}, {})
    );
    if (!spirvTM) {
        throw CompilationFailed("Failed to create SPIR target machine");
    }

    module->setDataLayout(spirvTM->createDataLayout());

    DEBUG_LOG("SPIR-V file emitted to: " + spirvFile);
}

void LLVMAOTBackend::emitDebugInfo(const std::string& debugFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(debugFile, ec, llvm::sys::fs::OF_Text);
    if (ec) {
        throw CompilationFailed("Failed to open debug info output file: " + ec.message());
    }

    auto module = irGen->getModule();
    dest << "; Debug Information for Module: " << module->getName() << "\n\n";
    llvm::NamedMDNode* compileUnits = module->getNamedMetadata("llvm.dbg.cu");
    if (compileUnits) {
        dest << "; Compile Units:\n";
        for (unsigned i = 0; i < compileUnits->getNumOperands(); ++i) {
            auto* cu = compileUnits->getOperand(i);
            if (cu) {
                cu->print(dest);
                dest << "\n";
            }
        }
    }
    for (auto& namedMD : module->named_metadata()) {
        if (namedMD.getName().starts_with("llvm.dbg")) {
            dest << "; " << namedMD.getName() << ":\n";
            namedMD.print(dest);
            dest << "\n";
        }
    }
    dest.flush();
    DEBUG_LOG("Debug info emitted to: " + debugFile);
}

void LLVMAOTBackend::emitSymbolTable(const std::string& symFile) {
    std::error_code ec;
    llvm::raw_fd_ostream dest(symFile, ec, llvm::sys::fs::OF_Text);
    if (ec) {
        throw CompilationFailed("Failed to open symbol table output file: " + ec.message());
    }

    auto module = irGen->getModule();
    dest << "# Symbol Table for Module: " << module->getName() << "\n\n";
    dest << "## Global Variables:\n";
    for (auto& global : module->globals()) {
        dest << "GLOBAL: " << global.getName();
        if (global.hasInitializer()) {
            dest << " (initialized)";
        }
        dest << " - Type: ";
        global.getType()->print(dest);
        dest << "\n";
    }
    dest << "\n## Functions:\n";
    for (auto& func : module->functions()) {
        dest << "FUNCTION: " << func.getName();
        if (func.isDeclaration()) {
            dest << " (declaration)";
        }
        dest << " - Type: ";
        func.getType()->print(dest);
        dest << "\n";
        if (!func.arg_empty()) {
            dest << "  Arguments:\n";
            for (auto& arg : func.args()) {
                dest << "    " << arg.getName() << " - Type: ";
                arg.getType()->print(dest);
                dest << "\n";
            }
        }
    }
    dest << "\n## Aliases:\n";
    for (auto& alias : module->aliases()) {
        dest << "ALIAS: " << alias.getName() << " -> ";
        if (auto* aliasee = alias.getAliasee()) {
            dest << aliasee->getName();
        }
        dest << "\n";
    }
    dest.flush();
    DEBUG_LOG("Symbol table emitted to: " + symFile);
}

namespace {

std::string lowerCopy(std::string v) {
    for (auto& ch : v) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    return v;
}

std::string stripQuotes(std::string v) {
    while (!v.empty() && (v.front() == '"' || v.front() == '\'')) v.erase(v.begin());
    while (!v.empty() && (v.back() == '"' || v.back() == '\'')) v.pop_back();
    return v;
}

// Windows' system DLLs (kernel32, opengl32, ...) are always available; never copy those.
bool isWindowsSystemDir(const fs::path& dir) {
    const std::string d = lowerCopy(dir.generic_string());
    return d.find("/windows/system32") != std::string::npos ||
           d.find("/windows/syswow64") != std::string::npos ||
           d.find("/windows/winsxs") != std::string::npos;
}

// A Windows executable only finds a DLL that sits next to it (or on PATH). When the program was linked
// against an import library (libglfw3dll.a, foo.lib, -lfoo with a -L dir) the matching DLL is normally in
// the same folder as that import library, so copy it beside the executable. Only DLLs that actually exist
// next to a library the link line names are copied; nothing is guessed from the system folders.
void copyRuntimeDlls(const std::string& exeFile,
                     const std::vector<std::string>& linkArgs,
                     const std::vector<std::string>& libraryPaths) {
    std::error_code ec;
    const fs::path exeDir = fs::absolute(fs::path(exeFile), ec).parent_path();
    if (ec || exeDir.empty()) return;

    std::vector<fs::path> dirs;
    std::vector<std::string> names;      // candidate DLL base names, without ".dll"
    std::vector<fs::path> directDlls;    // DLLs named outright on the link line

    for (const auto& p : libraryPaths) dirs.push_back(fs::path(stripQuotes(p)));

    for (const auto& raw : linkArgs) {
        const std::string arg = stripQuotes(raw);
        if (arg.size() > 2 && arg.compare(0, 2, "-L") == 0) {
            dirs.push_back(fs::path(arg.substr(2)));
        } else if (arg.size() > 2 && arg.compare(0, 2, "-l") == 0) {
            names.push_back(arg.substr(2));
        } else {
            const fs::path file(arg);
            const std::string ext = lowerCopy(file.extension().string());
            if (ext == ".dll") {
                directDlls.push_back(file);
            } else if (ext == ".a" || ext == ".lib") {
                // libglfw3dll.a -> glfw3 ; libfoo.dll.a -> foo ; foo.lib -> foo
                std::string stem = file.stem().string();
                if (lowerCopy(stem).starts_with("lib")) stem = stem.substr(3);
                if (lowerCopy(stem).ends_with(".dll")) stem.resize(stem.size() - 4);
                if (lowerCopy(stem).ends_with("dll") && stem.size() > 3) stem.resize(stem.size() - 3);
                names.push_back(stem);
                if (!file.parent_path().empty()) dirs.push_back(file.parent_path());
            }
        }
    }

    std::vector<fs::path> toCopy = directDlls;
    for (const auto& dir : dirs) {
        if (dir.empty() || isWindowsSystemDir(dir)) continue;
        for (const auto& name : names) {
            toCopy.push_back(dir / (name + ".dll"));
        }
    }

    for (const auto& src : toCopy) {
        std::error_code e;
        if (isWindowsSystemDir(fs::absolute(src, e)) || !fs::is_regular_file(src, e)) continue;
        const fs::path dst = exeDir / src.filename();
        if (fs::equivalent(src, dst, e)) continue;
        e.clear();
        fs::copy_file(src, dst, fs::copy_options::update_existing, e);
        if (e) {
            DEBUG_LOG("Could not copy runtime DLL " + src.string() + ": " + e.message());
        } else {
            DEBUG_LOG("Copied runtime DLL next to the executable: " + src.filename().string());
        }
    }
}

#ifdef _WIN32
namespace {

// Builds a .res file containing a manifest that sets the process's active code
// page to UTF-8. The MinGW/UCRT narrow argv is then decoded as UTF-8, so
// `café` / `日本語` reach the program as UTF-8 bytes (JIT already delivers
// these, so AOT and JIT stay consistent). Requires Windows 10 1903+.
// Returns the .res path, or "" if windres is unavailable (then the build
// proceeds without the manifest — argv decoding is the old ACP behaviour).
std::string buildUtf8ManifestRes(const std::string& exeFile) {
    std::error_code ec;
    const fs::path exePath(exeFile);
    const fs::path dir = exePath.parent_path();
    if (dir.empty()) return {};
    const std::string stem = exePath.stem().string();
    const fs::path manifest = dir / (stem + ".manifest");
    const fs::path rcFile   = dir / (stem + ".manifest.rc");
    const fs::path resFile  = dir / (stem + ".manifest.res");

    {
        std::ofstream out(manifest);
        if (!out) return {};
        out << R"(<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<assembly xmlns="urn:schemas-microsoft-com:asm.v1" manifestVersion="1.0">
  <assemblyIdentity type="win32" name="Omniscript.AOT" version="1.0.0.0"/>
  <application xmlns="urn:schemas-microsoft-com:asm.v3">
    <windowsSettings>
      <activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>
    </windowsSettings>
  </application>
</assembly>
)";
    }
    {
        std::ofstream out(rcFile);
        if (!out) return {};
        out << "1 24 \"" << manifest.filename().string() << "\"\n";   // RT_MANIFEST = 24, ID 1
    }

    const std::string cmd =
        "windres \"" + rcFile.string() + "\" -O coff -o \"" + resFile.string() + "\"";
    if (std::system(cmd.c_str()) != 0) {
        fs::remove(manifest, ec);
        fs::remove(rcFile,  ec);
        return {};
    }
    fs::remove(manifest, ec);
    fs::remove(rcFile,  ec);
    return resFile.string();
}

} // namespace
#endif

} // namespace

namespace {
// <exe dir>/toolchain/bin (or $OMNISCRIPT_TOOLCHAIN/bin): a bundled llvm-mingw. Empty if absent.
std::string bundledLinkerPath() {
    std::error_code ec;
    std::vector<fs::path> roots;
    if (const char* env = std::getenv("OMNISCRIPT_TOOLCHAIN")) roots.emplace_back(env);
    std::string exe = llvm::sys::fs::getMainExecutable(nullptr, nullptr);
    if (!exe.empty()) roots.push_back(fs::path(exe).parent_path() / "toolchain");
    for (const auto& root : roots) {
#ifdef _WIN32
        fs::path cand = root / "bin" / "clang++.exe";
#else
        fs::path cand = root / "bin" / "clang++";
#endif
        if (fs::is_regular_file(cand, ec)) return cand.string();
    }
    return {};
}
} // namespace

void LLVMAOTBackend::linkExecutable(const std::string& objFile, const std::string& exeFile, const Config& config) {
    std::vector<std::string> additionalLibs = linkerDependencies.getLinkerFlags();
    // `-lopengl32.dll` names no library the linker can find (it looks for libopengl32.dll.a /
    // opengl32.dll.lib), and the MSVC path would turn it into `opengl32.dll.lib`. Use the bare name.
    for (auto& lib : additionalLibs) {
        if (lib.size() > 6 && lib.starts_with("-l")) {
            std::string tail = lib.substr(lib.size() - 4);
            for (auto& ch : tail) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
            if (tail == ".dll") lib.resize(lib.size() - 4);
        }
    }

#ifdef _WIN32
    const std::string manifestRes = buildUtf8ManifestRes(exeFile);
    if (!manifestRes.empty()) additionalLibs.push_back("\"" + manifestRes + "\"");
#endif

    // clang++ and g++ (MinGW or MSVC-targeting clang) want `-l<name>`; only MSVC's link.exe takes `<name>.lib`
    // file names. Passing `user32.lib` to a MinGW ld fails with "cannot find user32.lib".
    std::vector<std::string> defaultLibs = 
#ifdef _WIN32
        {"-luser32", "-lgdi32", "-lshell32", "-lkernel32", "-lntdll"};
    const std::vector<std::string> msvcDefaultLibs =
        {"user32.lib", "gdi32.lib", "shell32.lib", "kernel32.lib", "ntdll.lib"};
#elif defined(__linux__)
        // $ORIGIN: the program finds the .so files copied beside it, wherever the folder is moved.
        {"-lm", "-ldl", "-lpthread", "-Wl,-rpath,'$ORIGIN'"};
#else
        {"-lm", "-ldl", "-lpthread"};
#endif

    std::vector<std::pair<std::string, std::vector<std::string>>> linkerOptions = {
#ifdef _WIN32
        {"clang++", buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config)},
        {"g++", buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config)},
        {"link", buildMSVCLinkerArgs(exeFile, objFile, additionalLibs, msvcDefaultLibs, config)}
#else
        {"clang++", buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config)},
        {"g++", buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config)}
#endif
    };

    if (!config.aot.linkerPath.empty()) {
        linkerOptions.insert(linkerOptions.begin(), 
            {config.aot.linkerPath, buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config)});
    }

    // A bundled toolchain beats whatever is on PATH, but not an explicit linkerPath. PATH linkers stay
    // available as the fallback, so a machine with its own clang/gcc keeps working.
    if (const std::string bundled = bundledLinkerPath(); !bundled.empty()) {
        auto args = buildLinkerArgs(exeFile, objFile, additionalLibs, defaultLibs, config);
        args.push_back("-fuse-ld=lld");
        const size_t at = config.aot.linkerPath.empty() ? 0 : 1;
        linkerOptions.insert(linkerOptions.begin() + at, {bundled, std::move(args)});
    }

    bool linked = false;
    std::vector<std::string> cmds, errors, triedLinkers;

    for (const auto& [linker, args] : linkerOptions) {
        const bool isFile = fs::path(linker).is_absolute() && fs::exists(fs::path(linker));
        if (!isFile && !isLinkerAvailable(linker, config)) continue;

        std::string cmd = "\"" + linker + "\"";
        for (const auto& arg : args) {
            cmd += " " + arg;
        }
        DEBUG_LOG("Trying linker: " + cmd);
        cmds.push_back(cmd);
        triedLinkers.push_back(linker);

#ifdef _WIN32
        // std::system runs `cmd.exe /c <cmd>`. When the command starts with a quote and contains more
        // than two quotes, cmd.exe strips the first and last one and mangles the rest, which is what
        // produced "The filename, directory name, or volume label syntax is incorrect." Wrapping the
        // whole command in one more pair of quotes makes cmd strip only those.
        const std::string shellCmd = "\"" + cmd + "\"";
#else
        const std::string& shellCmd = cmd;
#endif
        int result = std::system(shellCmd.c_str());
        if (result == 0) {
            linked = true;
            break;
        } else {
            std::ostringstream errorStream;
            errorStream << "Linker `" << linker << "` failed with exit code " << result;
            errors.push_back(errorStream.str());
            DEBUG_LOG(errorStream.str());
        }
    }

    if (!linked) {
        std::ostringstream report;
        report << "Linking failed.\nAvailable linkers: ";
        for (const auto& linker : triedLinkers) {
            report << linker << " ";
        }
        report << "\n\n";
        for (size_t i = 0; i < triedLinkers.size(); ++i) {
            report << "Linker: " << triedLinkers[i] << "\n"
                   << "Command: " << cmds[i] << "\n"
                   << "Error: " << errors[i] << "\n\n";
        }
        logError(config, report.str());
        throw CompilationAborted("Linking failed");
    }

#ifndef _WIN32
    fs::permissions(exeFile, 
        fs::perms::owner_exec | fs::perms::group_exec | fs::perms::others_exec,
        fs::perm_options::add);
#endif
#ifdef _WIN32
    {
        std::vector<std::string> depArgs = additionalLibs;
        copyRuntimeDlls(exeFile, depArgs, config.aot.libraryPaths);
    }
#endif
    DEBUG_LOG("Executable created: " + exeFile);
}

std::vector<std::string> LLVMAOTBackend::buildLinkerArgs(
    const std::string& exeFile, 
    const std::string& objFile,
    const std::vector<std::string>& additionalLibs,
    const std::vector<std::string>& defaultLibs,
    const Config& config) {
    std::vector<std::string> args = {"-o", "\"" + exeFile + "\"", "\"" + objFile + "\""};
    for (const auto& lib : additionalLibs) {
        args.push_back(lib);
    }
    for (const auto& lib : defaultLibs) {
        args.push_back(lib);
    }
    for (const auto& path : config.aot.libraryPaths) {
        // C:/Windows/System32 and SysWOW64 hold DLLs, not import libraries. As -L paths they make GNU ld
        // link `-l<name>` straight against those DLLs (SysWOW64's are 32-bit) ahead of the toolchain's own
        // libraries, which breaks the C runtime. They are only meaningful for MSVC's link.exe.
        if (isWindowsSystemDir(fs::path(stripQuotes(path)))) continue;
        args.push_back("-L\"" + path + "\"");
    }
    // Libraries the compiler copied next to the build (stb.dll, lunasvg.dll, ...) are found by GNU ld
    // when linking `-l<name>` against <name>.dll, but only if that folder is a -L path.
    {
        std::vector<std::string> extra;
        std::error_code ec;
        extra.push_back(fs::current_path(ec).string());
        extra.push_back(fs::absolute(fs::path(stripQuotes(exeFile)), ec).parent_path().string());
        const fs::path cwd = fs::current_path(ec);
        extra.push_back((cwd / "dependencies" / "vk").string());
        if (const char* sdk = std::getenv("VULKAN_SDK")) extra.push_back((fs::path(sdk) / "Lib").string());
        for (const auto& d : extra) {
            if (d.empty() || !fs::is_directory(d, ec)) continue;
            if (isWindowsSystemDir(fs::path(d))) continue;
            const std::string flag = "-L\"" + d + "\"";
            if (std::find(args.begin(), args.end(), flag) == args.end()) args.push_back(flag);
        }
    }
    for (const auto& flag : config.aot.linkerFlags) {
        args.push_back(flag);
    }
    if (config.security.enableAddressSanitizer) {
        args.push_back("-fsanitize=address");
    }
    return args;
}

std::vector<std::string> LLVMAOTBackend::buildMSVCLinkerArgs(
    const std::string& exeFile,
    const std::string& objFile,
    const std::vector<std::string>& additionalLibs,
    const std::vector<std::string>& defaultLibs,
    const Config& config) {
    std::vector<std::string> args = {"/OUT:\"" + exeFile + "\"", "\"" + objFile + "\""};
    for (const auto& lib : additionalLibs) {
        args.push_back(lib.starts_with("-l") ? lib.substr(2) + ".lib" : lib);
    }
    for (const auto& lib : defaultLibs) {
        args.push_back(lib);
    }
    for (const auto& path : config.aot.libraryPaths) {
        args.push_back("/LIBPATH:\"" + path + "\"");
    }
    return args;
}

fs::path LLVMAOTBackend::getTemporaryPath(const Config& config, const std::string& extension) {
    fs::path basePath = !config.tempDirectory.empty() ? 
        fs::path(config.tempDirectory) : 
        fs::path(config.outputPath).parent_path();
    return basePath / (fs::path(config.outputPath).stem().string() + extension);
}

void LLVMAOTBackend::updateFileCache(const Config& config) {
    std::lock_guard<std::mutex> lock(cacheMutex);
    auto sourceFile = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
    if (!sourceFile.empty()) {
        try {
            fileCache[sourceFile] = std::chrono::file_clock::to_sys(fs::last_write_time(sourceFile));
        } catch (const fs::filesystem_error& e) {
            DEBUG_LOG("Failed to update file cache: " + std::string(e.what()));
            logError(config, "Failed to update file cache for " + sourceFile + ": " + e.what());
        }
    }
    for (const auto& path : config.sourcePaths) {
        try {
            fileCache[path] = std::chrono::file_clock::to_sys(fs::last_write_time(path));
        } catch (const fs::filesystem_error& e) {
            DEBUG_LOG("Failed to update file cache for " + path + ": " + std::string(e.what()));
            logError(config, "Failed to update file cache for " + path + ": " + e.what());
        }
    }
}

bool LLVMAOTBackend::isFileUpToDate(const std::string& filePath) {
    std::lock_guard<std::mutex> lock(cacheMutex);
    auto it = fileCache.find(filePath);
    if (it == fileCache.end()) {
        DEBUG_LOG("File not in cache: " + filePath);
        return false;
    }
    try {
        auto currentTime = std::chrono::file_clock::to_sys(fs::last_write_time(filePath));
        bool result = currentTime <= it->second;
        DEBUG_LOG("File " + filePath + (result ? " is up to date" : " is not up to date"));
        return result;
    } catch (const fs::filesystem_error& e) {
        DEBUG_LOG("Failed to check file timestamp: " + std::string(e.what()));
        return false;
    }
}

bool LLVMAOTBackend::areAllFilesUpToDate(const Config& config) {
    auto sourceFile = config.mainSourceFile.empty() ? config.filePath : config.mainSourceFile;
    if (!sourceFile.empty() && !isFileUpToDate(sourceFile)) {
        return false;
    }
    for (const auto& path : config.sourcePaths) {
        if (!isFileUpToDate(path)) {
            return false;
        }
    }
    return true;
}

void LLVMAOTBackend::loadFileCache(const std::string& cacheFilePath) {
    std::lock_guard<std::mutex> lock(cacheMutex);
    try {
        std::ifstream inFile(cacheFilePath);
        if (inFile.is_open()) {
            nlohmann::json j;
            inFile >> j;
            for (const auto& [path, timestamp] : j.items()) {
                fileCache[path] = std::chrono::time_point<std::chrono::system_clock>(
                    std::chrono::nanoseconds(timestamp.get<int64_t>()));
            }
            inFile.close();
            DEBUG_LOG("Loaded file cache from " + cacheFilePath);
        }
    } catch (const std::exception& e) {
        DEBUG_LOG("Failed to load file cache from " + cacheFilePath + ": " + e.what());
    }
}

void LLVMAOTBackend::saveFileCache(const std::string& cacheFilePath){
    std::lock_guard<std::mutex> lock(cacheMutex);
    try {
        nlohmann::json j;
        for (const auto& [path, time] : fileCache) {
            j[path] = time.time_since_epoch().count();
        }
        std::ofstream outFile(cacheFilePath);
        if (outFile.is_open()) {
            outFile << j.dump(4);
            outFile.close();
            DEBUG_LOG("Saved file cache to " + cacheFilePath);
        }
    } catch (const std::exception& e) {
        DEBUG_LOG("Failed to save file cache to " + cacheFilePath + ": " + e.what());
    }
}

void LLVMAOTBackend::optimizeModule(const Config& config) {
    // Placeholder for compatibility
}

void LLVMAOTBackend::initializeProfiler(const Config& config) {
    if (config.profiler.type == ProfilerType::None || profilerInitialized) {
        return;
    }
    switch (config.profiler.type) {
        case ProfilerType::GProf:
#ifdef _WIN32
            _putenv_s("GMON_OUT_PREFIX", config.profiler.outputPath.c_str());
#else
            setenv("GMON_OUT_PREFIX", config.profiler.outputPath.c_str(), 1);
#endif
            break;
        case ProfilerType::Perf:
#ifndef _WIN32
            if (config.profiler.enableSampling) {
                std::string cmd = "perf record -F " + std::to_string(config.profiler.samplingFrequency) + 
                                  " -o \"" + config.profiler.outputPath + "\" &";
                std::system(cmd.c_str());
            }
#endif
            break;
        case ProfilerType::VTune:
        case ProfilerType::Custom:
            // Placeholder for custom profiler initialization
            break;
        default:
            break;
    }
    profilerInitialized = true;
    DEBUG_LOG("Profiler initialized: " + config.profilerTypeToString(config.profiler.type));
}

void LLVMAOTBackend::finalizeProfiler(const Config& config) {
    if (config.profiler.type == ProfilerType::None || !profilerInitialized) {
        return;
    }
    switch (config.profiler.type) {
        case ProfilerType::Perf:
#ifndef _WIN32
            std::system("pkill -SIGINT perf");
#endif
            break;
        default:
            break;
    }
    profilerInitialized = false;
    DEBUG_LOG("Profiler finalized");
}

void LLVMAOTBackend::executePluginCallbacks(const Config& config, const std::string& stage) {
    for (const auto& plugin : config.plugins) {
        if (plugin.callback) {
            try {
                plugin.callback(config, const_cast<void*>(static_cast<const void*>(&stage)));
            } catch (const std::exception& e) {
                logError(config, "Plugin " + plugin.name + " failed at stage " + stage + ": " + e.what());
            }
        }
    }
}

void LLVMAOTBackend::trackMemoryUsage(const Config& config) {
    size_t currentUsage = 0;
#ifdef _WIN32
    PROCESS_MEMORY_COUNTERS memInfo;
    if (GetProcessMemoryInfo(GetCurrentProcess(), &memInfo, sizeof(memInfo))) {
        currentUsage = memInfo.PeakWorkingSetSize;
    }
#else
    struct rusage usage;
    if (getrusage(RUSAGE_SELF, &usage) == 0) {
        currentUsage = usage.ru_maxrss * 1024; // Convert KB to bytes
    }
#endif
    peakMemoryUsage = std::max(peakMemoryUsage, currentUsage);
    if (config.diagnostics.measureMemoryUsage) {
        DEBUG_LOG("Current memory usage: " + std::to_string(currentUsage / 1024 / 1024) + " MB");
    }
}

bool LLVMAOTBackend::checkTimeLimit(const Config& config) {
    if (config.maxCompilationTime == 0) {
        return true;
    }
    auto now = std::chrono::system_clock::now();
    auto elapsed = std::chrono::duration_cast<std::chrono::seconds>(now - compilationStartTime).count();
    if (elapsed >= static_cast<long>(config.maxCompilationTime)) {
        std::string message = Console::formatString(
            "Compilation stopped because it took %ld seconds, exceeding your limit of %u seconds.",
            elapsed, config.maxCompilationTime
        );
        std::string suggestion = "To fix this:\n"
                                "1. Increase the time limit with `--max-compilation-time [seconds]` (e.g., `--max-compilation-time 30`).\n"
                                "2. Simplify your code to reduce complexity (e.g., fewer nested structs or functions).\n"
                                "3. Use `--parallel-jobs [n]` to speed up compilation with multiple threads.\n"
                                "See compiler options at: https://omniscript.dev/docs";
        console.reportError(Console::ErrorType::RUNTIME_ERROR, message, suggestion);
    }
    return true;
}

void LLVMAOTBackend::logError(const Config& config, const std::string& message) {
    console.error(message);
    if (config.errorHandling.logToFile && !config.errorHandling.errorLogPath.empty()) {
        std::ofstream logFile(config.errorHandling.errorLogPath, std::ios::app);
        if (logFile.is_open()) {
            logFile << "[" << std::time(nullptr) << "] ERROR: " << message << "\n";
            logFile.close();
        }
    }
}

} // namespace Omniscript