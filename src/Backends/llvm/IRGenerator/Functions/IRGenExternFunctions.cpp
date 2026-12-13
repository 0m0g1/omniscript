#include <sys/stat.h>
#include "IRGenFunctionsInternal.h"

namespace Omniscript {

namespace {
// POSIX libc functions that Linux, Android and macOS all export. The host's C library can't answer for a
// cross target (msvcrt only has "_fdopen"), so these are declared directly and the target linker binds them.
bool isPosixLibcFunction(const std::string& name) {
    static const std::unordered_set<std::string> names = {
        "fdopen", "fileno", "popen", "pclose", "getline", "strdup", "strcasecmp", "strncasecmp",
        "open", "close", "read", "write", "lseek", "isatty", "unlink", "rmdir", "mkdir", "chdir", "getcwd",
        "stat", "opendir", "readdir", "closedir", "realpath", "setenv", "unsetenv", "getpid",
        "usleep", "nanosleep", "clock_gettime", "gettimeofday", "localtime_r", "gmtime_r", "sysconf",
        "pthread_create", "pthread_detach",
        // threads, mutexes and condition variables (standard/1/platform/android/c/thread.os)
        "pthread_join", "pthread_mutexattr_init", "pthread_mutexattr_settype", "pthread_mutexattr_destroy",
        "pthread_mutex_init", "pthread_mutex_lock", "pthread_mutex_trylock", "pthread_mutex_unlock",
        "pthread_mutex_destroy", "pthread_cond_init", "pthread_cond_wait", "pthread_cond_timedwait",
        "pthread_cond_signal", "pthread_cond_broadcast", "gettid", "sched_yield",
        // files (standard/1/platform/android/c/fs.os); "access" is the one the os.os overlay says cannot be resolved
        "mkstemp", "access"
    };
    return names.count(name) != 0;
}
} // namespace

llvm::Function* IRGenerator::createExternFunction(
    std::shared_ptr<FunctionExpression> func,
    SymbolTableType scope
) {
    std::string& name = func->mangledName;
    std::string& externName = func->externName;

    // Reuse an existing declaration of this extern. A C symbol has exactly one
    // linker-visible name; creating a second llvm::Function with the same
    // externName gets auto-suffixed to "foo.1", "foo.2" ... which are not real
    // exports and break the AOT link. Types may differ between declarations;
    // the C ABI does not care, so the first one wins.
    if (llvm::Function* existing = Module->getFunction(externName)) {
        activeScope->set(name, existing);
        if (!externName.empty() && externName != name) {
            activeScope->set(externName, existing);
        }
        return existing;
    }
    
    // Resolve platform-specific library paths
    auto targetOS = configs.resolveTargetOS();
    std::string genericStatic;
    std::string genericDynamic;
    
    // Select appropriate library paths based on target OS and compilation mode
    switch (targetOS) {
        case TargetOS::Windows:
            genericStatic = !func->windowsStatic.empty() ? func->windowsStatic : func->genericStatic;
            genericDynamic = !func->windowsDynamic.empty() ? func->windowsDynamic : func->genericDynamic;
            break;
            
        case TargetOS::Linux:
        case TargetOS::FreeBSD:
        case TargetOS::Android:
            genericStatic = !func->linuxStatic.empty() ? func->linuxStatic : func->genericStatic;
            genericDynamic = !func->linuxShared.empty() ? func->linuxShared : func->genericDynamic;
            break;
            
        case TargetOS::MacOS:
        case TargetOS::iOS:
            genericStatic = !func->macosStatic.empty() ? func->macosStatic : func->genericStatic;
            genericDynamic = !func->macosShared.empty() ? func->macosShared : func->genericDynamic;
            break;
            
        case TargetOS::WebAssembly:
            // WebAssembly typically uses static linking or imports
            genericStatic = func->genericStatic;
            genericDynamic = func->genericDynamic;
            break;
            
        default:
            // Fallback to generic paths
            genericStatic = func->genericStatic;
            genericDynamic = func->genericDynamic;
            break;
    }
    
    // Fallback to legacy fields if platform-specific ones are empty
    if (genericStatic.empty() && !func->genericStatic.empty()) {
        genericStatic = func->genericStatic;
    }
    if (genericDynamic.empty() && !func->genericDynamic.empty()) {
        genericDynamic = func->genericDynamic;
    }

        // Treat "C"/"C++" as C/C++ linkage from the process image, not as a library path.
    if (genericDynamic == "C" || genericDynamic == "C++" || genericDynamic == "c" || genericDynamic == "c++") {
        genericDynamic.clear();
        genericStatic.clear();
    }

    // A library that is not found as written (bare name, wrong folder) is looked up under ./dependencies.
    {
        const bool preferMingw = (targetOS == TargetOS::Windows);
        std::string located = findLibraryInDependencies(genericDynamic, preferMingw);
        if (!located.empty()) {
            DEBUG_LOG("[Extern] Located dynamic library '" + genericDynamic + "' at '" + located + "'");
            genericDynamic = located;
        }
        located = findLibraryInDependencies(genericStatic, preferMingw);
        if (!located.empty()) {
            DEBUG_LOG("[Extern] Located static library '" + genericStatic + "' at '" + located + "'");
            genericStatic = located;
        }
    }
    
    // The extern lists libraries, but none for this target (e.g. only "ws2_32.dll" on a Linux build).
    // Without this check the function falls through to the C-library resolver, which can bind a
    // same-named libc symbol (socket, send, ...) to a declaration written for the Windows ABI, or
    // report a "Failed to resolve" error that does not say why.
    if (genericDynamic.empty() && genericStatic.empty()) {
        const std::string* listed = nullptr;
        for (const std::string* p : { &func->windowsDynamic, &func->windowsStatic,
                                      &func->linuxShared,    &func->linuxStatic,
                                      &func->macosShared,    &func->macosStatic }) {
            if (!p->empty()) { listed = p; break; }
        }
        if (listed) {
            console.reportError(Console::LINK_ERROR,
                "Extern function '" + externName + "' lists only '" + *listed +
                "'; no library was given for target " + targetOSDisplayName(targetOS) +
                ". Add a library for this target to the extern, or import the platform module for it.",
                func->getSpan());
            return nullptr;
        }
    }

    llvm::Type* returnType = resolveLLVMType(func->returnType);
    std::vector<std::shared_ptr<Expression>>& params = func->parameters;
    bool isVarArg = func->isVarArg;

    std::vector<llvm::Type*> paramTypes;
    for (const auto& param : params) {
        paramTypes.push_back(resolveLLVMType(param->getType()));
    }

    llvm::FunctionType* funcType = llvm::FunctionType::get(returnType, paramTypes, isVarArg);
    llvm::Function* function = nullptr;

    // Not a library symbol: the backend defines it once `main` exists (for code that must start the program
    // itself, like the Android activity glue).
    if (externName == "__omni_run_program") {
        function = llvm::Function::Create(funcType, llvm::Function::ExternalLinkage, externName,
                                          currentModule ? &*currentModule : &*Module);
        activeScope->set(name, function);
        activeScope->set(externName, function);
        return function;
    }

    // Enhanced resolver selection logic
    auto tryAddResolver = [&](const std::string& libPath, auto&& resolverFactory) -> ExternalFunctionResolver* {
        if (resolvers.find(libPath) == resolvers.end()) {
            try {
                addExternalResolver(libPath, resolverFactory());
            } catch (const std::exception& e) {
                console.reportError(Console::SEMANTIC_ERROR, "Failed to add resolver for " + libPath + ": " + e.what(), func->getSpan());
                return nullptr;
            }
        }
        auto it = resolvers.find(libPath);
        return (it != resolvers.end()) ? it->second.get() : nullptr;
    };
    
    // Helper function to check if a library is a system library that doesn't need copying
    auto isSystemLibrary = [&](const std::string& libPath) -> bool {
        if (libPath.empty() || libPath == "C") return true;
        
        // System libraries based on OS
        if (targetOS == TargetOS::Windows) {
            std::string filename = libPath;
            size_t lastSlash = libPath.find_last_of("/\\");
            if (lastSlash != std::string::npos) {
                filename = libPath.substr(lastSlash + 1);
            }
            
            // Convert to lowercase for comparison
            std::transform(filename.begin(), filename.end(), filename.begin(), ::tolower);
            
            // Windows system DLLs that are always available
            return filename == "kernel32.dll" || filename == "user32.dll" || 
                   filename == "gdi32.dll" || filename == "msvcrt.dll" ||
                   filename == "advapi32.dll" || filename == "shell32.dll" ||
                   filename == "ole32.dll" || filename == "oleaut32.dll" ||
                   filename == "winmm.dll" || filename == "ws2_32.dll" ||
                   filename == "vulkan-1.dll" || filename == "opengl32.dll";
        }
        
        // For Unix-like systems, check if it's a system library path
        return libPath.find("/lib/") != std::string::npos || 
               libPath.find("/usr/lib/") != std::string::npos ||
               libPath.find("/usr/local/lib/") != std::string::npos ||
               libPath == "libc.so" || libPath == "libm.so" || 
               libPath == "libpthread.so" || libPath == "libdl.so";
    };
    
    // Helper function to create directories recursively
    std::function<bool(const std::string&)> createDirectoryRecursive = [&](const std::string& path) -> bool {
        if (path.empty()) return true;
        
        // Check if directory already exists
        struct stat st;
        if (stat(path.c_str(), &st) == 0) {
        #ifdef _WIN32
            if (st.st_mode & _S_IFDIR) {
                return true;
            }
        #else
            if (S_ISDIR(st.st_mode)) {
                return true;
            }
        #endif
        }
        
        // Find parent directory
        size_t lastSlash = path.find_last_of("/\\");
        if (lastSlash != std::string::npos) {
            std::string parent = path.substr(0, lastSlash);
            if (!createDirectoryRecursive(parent)) {
                return false;
            }
        }
        
        // Create this directory
        #ifdef _WIN32
            return CreateDirectoryA(path.c_str(), NULL) != 0 || GetLastError() == ERROR_ALREADY_EXISTS;
        #else
            return mkdir(path.c_str(), 0755) == 0 || errno == EEXIST;
        #endif
    };
    
    // Helper function to copy DLL to output directory if needed
    auto copyDllToOutputDir = [&](const std::string& dllPath) -> std::string {
        if (isSystemLibrary(dllPath)) {
            return dllPath; // Don't copy system libraries
        }
        
        // Extract filename from full path
        std::string filename = dllPath;
        size_t lastSlash = dllPath.find_last_of("/\\");
        if (lastSlash != std::string::npos) {
            filename = dllPath.substr(lastSlash + 1);
        }
        
        // Get output directory from config
        std::string outputDir = configs.outputPath;
        if (outputDir.empty()) {
            outputDir = "."; // Default to current directory
        }
        
        // Remove filename from outputPath if it contains one
        size_t lastDot = outputDir.find_last_of(".");
        size_t lastSlashInOutput = outputDir.find_last_of("/\\");
        std::error_code dirError;
        const bool namesFile = !std::filesystem::is_directory(outputDir, dirError);   // `-o app` has no extension
        if (namesFile && (!configs.outputPath.empty() || lastDot != std::string::npos)) {
            // outputPath contains a filename, extract directory
            if (lastSlashInOutput != std::string::npos) {
                outputDir = outputDir.substr(0, lastSlashInOutput);
            } else {
                outputDir = ".";
            }
        }
        
        // Create output directory if it doesn't exist
        if (!createDirectoryRecursive(outputDir)) {
            console.reportError(Console::IO_ERROR, "Failed to create output directory: " + outputDir, func->getSpan());
            return dllPath;
        }
        
        std::string destPath = outputDir + "/" + filename;
        
        // Check if DLL already exists in output directory
        if (fileExists(destPath)) {
            return destPath; // Already exists, use it
        }
        
        // Check if source DLL exists
        if (!fileExists(dllPath)) {
            return dllPath; // Return original path, let error handling deal with it
        }
        
        // Copy DLL to output directory
        try {
            std::ifstream src(dllPath, std::ios::binary);
            if (!src.is_open()) {
                console.reportError(Console::IO_ERROR, "Failed to open source DLL: " + dllPath, func->getSpan());
                return dllPath;
            }
            
            std::ofstream dest(destPath, std::ios::binary);
            if (!dest.is_open()) {
                console.reportError(Console::IO_ERROR, "Failed to create destination DLL: " + destPath, func->getSpan());
                return dllPath;
            }
            
            dest << src.rdbuf();
            src.close();
            dest.close();
            
            if (configs.diagnostics.verbose) console.info("Copied DLL: " + dllPath + " -> " + destPath);
            return destPath;
            
        } catch (const std::exception& e) {
            console.reportError(Console::IO_ERROR, "Failed to copy DLL " + dllPath + " to " + destPath + ": " + e.what(), func->getSpan());
            return dllPath;
        }
    };
    
    // Helper function to delete copied DLL if it's not needed
    auto deleteUnusedDll = [&](const std::string& dllPath) -> void {
        if (isSystemLibrary(dllPath) || dllPath.empty()) {
            return; // Don't delete system libraries
        }
        
        // Extract filename from full path
        std::string filename = dllPath;
        size_t lastSlash = dllPath.find_last_of("/\\");
        if (lastSlash != std::string::npos) {
            filename = dllPath.substr(lastSlash + 1);
        }
        
        // Get output directory from config
        std::string outputDir = configs.outputPath;
        if (outputDir.empty()) {
            outputDir = ".";
        }
        
        // Remove filename from outputPath if it contains one
        size_t lastDot = outputDir.find_last_of(".");
        size_t lastSlashInOutput = outputDir.find_last_of("/\\");
        if (lastDot != std::string::npos && (lastSlashInOutput == std::string::npos || lastDot > lastSlashInOutput)) {
            if (lastSlashInOutput != std::string::npos) {
                outputDir = outputDir.substr(0, lastSlashInOutput);
            } else {
                outputDir = ".";
            }
        }
        
        std::string destPath = outputDir + "/" + filename;
        
        // Only delete if it exists and is different from the original path
        if (fileExists(destPath) && destPath != dllPath) {
            try {
                std::remove(destPath.c_str());
                if (configs.diagnostics.verbose) console.info("Deleted unused DLL: " + destPath);
            } catch (const std::exception& e) {
                console.reportError(Console::IO_ERROR, "Failed to delete unused DLL " + destPath + ": " + e.what(), func->getSpan());
            }
        }
    };
    
    if (configs.mode == CompileMode::JIT) {
        if (genericDynamic.empty() && genericStatic.empty()) {
            // Linkage-only extern (`extern "C" fn snprintf(...)` without a library).
            // Use CStdLibResolver, which searches the process image (msvcrt.dll is always loaded).
            auto resolver = tryAddResolver("<process>", [&]() {
                return std::make_unique<CStdLibResolver>();
            });
            if (resolver) {
                function = resolver->resolve(*this, externName, funcType, linkerDependencies);
            }
        } else if (!isBareLibraryName(genericDynamic) &&
                   !fileExists(genericDynamic) &&
                   (resolvers.find(genericDynamic) == resolvers.end()) &&
                   genericDynamic != "C") {
            // existing missing-library reporting
            static std::unordered_set<std::string> reportedMissingLibs;
            if (reportedMissingLibs.insert(genericDynamic).second) {
                console.reportError(Console::LINK_ERROR, "Dynamic library '" + genericDynamic +
                                     "' was not found (first needed by function '" + name + "').",
                                     func->getSpan());
            }
            return nullptr;
        } else {
            auto resolver = tryAddResolver(genericDynamic, [&]() {
                return std::make_unique<DynamicLibraryResolver>(genericDynamic);
            });
            if (resolver) {
                function = resolver->resolve(*this, externName, funcType, linkerDependencies);
            }
        }
    } else {
        // AOT mode - enhanced static/dynamic library handling with dynamic Windows API detection
        bool staticExists = !genericStatic.empty() && fileExists(genericStatic);
        bool dynamicExists = !genericDynamic.empty() &&
                             (fileExists(genericDynamic) || isBareLibraryName(genericDynamic));
        
        // Store original dynamic path for potential cleanup
        std::string originalDynamicPath = genericDynamic;
        std::string copiedDynamicPath;
        bool dynamicWasCopied = false;
        bool resolvedWithStatic = false;

        // Linkage-only externs the Windows CRTs don't export (UCRT's snprintf is an inline
        // header wrapper). The JIT uses an engine-side shim (os_snprintf); an AOT binary has
        // no such shim, so declare the real symbol and let the linker take it from the
        // MinGW runtime (libmingwex provides snprintf / vsnprintf).
        if (!staticExists && !dynamicExists && genericStatic.empty() && genericDynamic.empty() &&
            (externName == "snprintf" || externName == "vsnprintf" ||
             externName == "sprintf"  || externName == "vsprintf")) {
            function = Module->getFunction(externName);
            if (!function) {
                function = llvm::Function::Create(funcType, llvm::Function::ExternalLinkage,
                                                  externName, Module.get());
            }
        }

        // Android target, no library listed: NDK system libraries (liblog, libandroid, libvulkan,
        // libEGL, ...) are chosen by symbol name and added to the link line as -l flags. The host OS
        // does not matter, so this also works when cross-compiling from Windows.
        if (!function && !staticExists && !dynamicExists &&
            genericStatic.empty() && genericDynamic.empty() &&
            targetOS == TargetOS::Android) {
            auto resolver = tryAddResolver("<android>", [&]() -> std::unique_ptr<ExternalFunctionResolver> {
                return std::make_unique<AndroidResolver>();
            });
            if (resolver) {
                function = resolver->resolve(*this, externName, funcType, linkerDependencies);
            }
        }

        if (!function && !staticExists && !dynamicExists &&
            genericStatic.empty() && genericDynamic.empty() &&
            (targetOS == TargetOS::Linux || targetOS == TargetOS::Android || targetOS == TargetOS::MacOS) &&
            isPosixLibcFunction(externName)) {
            function = llvm::Function::Create(funcType, llvm::Function::ExternalLinkage,
                                              externName, Module.get());
        }

        if (!function && !staticExists && !dynamicExists) {
            // Try common system libraries as fallback - user should provide explicit paths
            if (CStdLibResolver::isCStdLibFunction(externName)) {
                if (targetOS == TargetOS::Windows) {
                    genericStatic = "msvcrt.lib";
                    genericDynamic = "msvcrt.dll";
                } else {
                    genericStatic = "libc.a";
                    genericDynamic = "libc.so";
                }
                staticExists = true;
                dynamicExists = true;
            }
            // For Windows API functions, try to auto-detect the library
            else if (targetOS == TargetOS::Windows && WindowsAPIResolver::isLikelyWindowsAPIFunction(externName)) {
                // Get the likely library name for this function
                std::string detectedLib = WindowsAPIResolver::getRequiredLibraryForFunction(externName);
                genericStatic = detectedLib + ".lib";
                genericDynamic = detectedLib + ".dll";
                staticExists = true;
                dynamicExists = true;
                if (configs.diagnostics.verbose) console.info("Auto-detected Windows API function '" + externName + "' in library: " + detectedLib);
            }
        }

        // Try static library first
        if (staticExists) {
            // Skip symbol existence check for Windows system libraries
            bool isWindowsSystemLib = (targetOS == TargetOS::Windows) && 
                                     WindowsAPIResolver::isWindowsSystemLibrary(genericStatic);
            if (!isWindowsSystemLib && !ExternalFunctionResolver::isSystemLibrary(genericStatic) && 
                !symbolExistsInStaticLib(genericStatic, externName)) {
                console.reportError(Console::LINK_ERROR, "Symbol '" + externName + "' not found in static library: " + genericStatic, func->getSpan());
                staticExists = false; // Mark as not usable
            } else {
                auto resolver = tryAddResolver(genericStatic, [&]() -> std::unique_ptr<ExternalFunctionResolver> {
                    if (CStdLibResolver::isCStdLibFunction(externName)) {
                        return std::make_unique<CStdLibResolver>();
                    } else if (targetOS == TargetOS::Windows && WindowsAPIResolver::isWindowsSystemLibrary(genericStatic)) {
                        // Create a resolver that knows about the specific library
                        return std::make_unique<WindowsAPIResolver>(genericStatic);
                    } else {
                        return std::make_unique<StaticLibraryResolver>(genericStatic);
                    }
                });

                if (resolver) {
                    function = resolver->resolve(*this, externName, funcType, linkerDependencies);
                    if (function) {
                        resolvedWithStatic = true;
                    }
                }
            }
        }

        // If static resolution failed, try dynamic library
        if (!function && dynamicExists && !targetRunsOnHost(targetOS)) {
            // Cross target: never load the library into the host process (a Linux "m" or
            // "pthread" can not be LoadLibrary'd on Windows). Declare the symbol and record
            // the library so the backend passes it to the target linker as a -l flag.
            function = Module->getFunction(externName);
            if (!function) {
                function = llvm::Function::Create(funcType, llvm::Function::ExternalLinkage,
                                                  externName, Module.get());
            }
            LinkDependencies::LibraryInfo info;
            info.name = genericDynamic;
            info.path = genericDynamic;
            linkerDependencies.addRequiredLibrary(genericDynamic, info);
        } else if (!function && dynamicExists) {
            // Copy dynamic library to output directory for AOT mode
            copiedDynamicPath = copyDllToOutputDir(genericDynamic);
            dynamicWasCopied = (copiedDynamicPath != genericDynamic);
            
            auto resolver = tryAddResolver(originalDynamicPath, [&]() -> std::unique_ptr<ExternalFunctionResolver> {
                // Always use DynamicLibraryResolver for dynamic libraries
                return std::make_unique<DynamicLibraryResolver>(originalDynamicPath);
            });

            if (resolver) {
                // For dynamic libraries, don't add linker dependencies
                function = resolver->resolve(*this, externName, funcType, linkerDependencies);
                
                // If dynamic resolution failed after copying, clean up the copied DLL
                if (!function && dynamicWasCopied) {
                    deleteUnusedDll(originalDynamicPath);
                }
            } else if (dynamicWasCopied) {
                // If resolver creation failed after copying, clean up the copied DLL
                deleteUnusedDll(originalDynamicPath);
            }
        }
        
        // If we successfully resolved with static library but had copied a dynamic library earlier, clean it up
        if (resolvedWithStatic && dynamicWasCopied) {
            deleteUnusedDll(originalDynamicPath);
        }
    }

    if (!function) {
        if (targetOS != TargetOS::Windows && WindowsAPIResolver::isLikelyWindowsAPIFunction(externName)) {
            console.reportError(Console::LINK_ERROR,
                "'" + externName + "' is a Windows API function and does not exist on target " +
                std::string(targetOSDisplayName(targetOS)) +
                ". Use the platform module for this target instead of declaring it directly.",
                func->getSpan());
            return nullptr;
        }
        console.reportError(Console::LINK_ERROR, "Failed to resolve external function: " + externName + 
                     " (searched in static: '" + genericStatic + 
                     "', dynamic: '" + genericDynamic + "')" +
                     (targetOS != TargetOS::Windows
                          ? std::string("; target is ") + targetOSDisplayName(targetOS) +
                            ", and the declaration may be Windows-only"
                          : std::string()),
                     func->getSpan());
        return nullptr;
    }

    // Register under the mangled name (e.g. "fabs(Double)") for CallExpression's
    // callee lookup.
    activeScope->set(name, function);

    // Also register under the bare / extern name so `createCall` can find it
    // when called with either name form.
    if (!externName.empty() && externName != name) {
        activeScope->set(externName, function);
    }
    return function;
}

llvm::Function* IRGenerator::createIntrinsicFunction( 
    const std::string& name,
    const std::string& intrinsicName,
    llvm::Type* returnType
) {
    DEBUG_LOG("Creating intrinsic function by name: " + intrinsicName);

    // Look up the intrinsic ID by name
    llvm::Intrinsic::ID intrinsicID = llvm::Intrinsic::lookupIntrinsicID(intrinsicName);
    if (intrinsicID == llvm::Intrinsic::not_intrinsic) {
        console.reportError(Console::LINK_ERROR, "Unknown intrinsic function: " + intrinsicName, FileSpan{});
        return nullptr;
    }

    // Get the intrinsic function declaration passing only the return type
    llvm::Function* intrinsicFunc = llvm::Intrinsic::getOrInsertDeclaration(
        currentModule,
        intrinsicID,
        { returnType }
    );

    if (!intrinsicFunc) {
        console.reportError(Console::LINK_ERROR, "Failed to declare intrinsic: " + name, FileSpan{});
        return nullptr;
    }

    // Register it in the current scope (optional)
    activeScope->set(name, intrinsicFunc);
    DEBUG_LOG("Registered intrinsic in scope: " + intrinsicFunc->getName().str());

    return intrinsicFunc;
}

}