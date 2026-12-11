// IRGenFunctionsInternal.h
// Shared includes and file-local helpers for the IRGenFunctions.cpp split.
// Private to these files: include it only from the .cpp files next to it.
#pragma once
// src\Backends\llvm\IRGenerator\IRGenFunctions.cpp
// src/Backends/LLVM/IRGenFunctions.cpp
#include <omniscript/Types/Types.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Semantic/FunctionAttributes.h>

#include <omniscript/Backends/LLVM/IRGenerator.h>
#include <omniscript/Backends/LLVM/LLVMExternalFunctionResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/CLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/LinuxLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/PosixLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/DarwinLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/AndroidLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/WindowsAPILLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/WebAssemblyLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/SmartPlatformLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/StaticLibraryLLVMResolver.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/DynamicLibraryLLVMResolver.h>

#include <algorithm>
#include <map>
#include <functional>
#include <cctype>
#include <filesystem>
#include <string>
#include <system_error>
#include <unordered_map>
#include <unordered_set>
#include <vector>

#ifdef _WIN32
    #include <sys/stat.h>
#endif

namespace Omniscript { std::string canonicalTypeName(const std::string& name); }

namespace Omniscript {

// Step 6c: vtable registries (defined in IRGeneratorObjects.cpp) and the vtable globals created so far, per module.
// A vtable global is created (declaration only) by the first constructor that stores it; its initializer is filled by
// addMainFunction once every method function exists.
std::unordered_map<std::string, std::vector<std::string>>& classVTableSlots();
std::unordered_map<std::string, std::vector<std::string>>& classVTableKeys();
std::unordered_map<std::string, std::vector<unsigned>>& classVptrPaths();
namespace {
std::map<std::pair<llvm::Module*, std::string>, llvm::GlobalVariable*>& vtableGlobals() {
    static std::map<std::pair<llvm::Module*, std::string>, llvm::GlobalVariable*> m;
    return m;
}
} // namespace
llvm::GlobalVariable* getOrCreateVTableGlobal(llvm::Module* mod, const std::string& cls);
// ---- Stage C2a: interface method tables. One constant global `itable.<Type>.<Interface>` per (type, interface) promise,
// slots in interface declaration order. Created as a declaration by the first upcast; filled by fillVTables once every
// method function exists. The implementation of each slot was recorded by checkInterfaceConformance.
size_t interfaceMethodCount(const std::string& iface);                                                // ParseObjects.cpp
std::string interfaceSlotImplName(const std::string& type, const std::string& iface, size_t slot);   // ParseObjects.cpp
namespace {
std::map<std::pair<llvm::Module*, std::string>, llvm::GlobalVariable*>& interfaceTableGlobals() {
    static std::map<std::pair<llvm::Module*, std::string>, llvm::GlobalVariable*> m;   // key: "Type|Iface"
    return m;
}
} // namespace
llvm::GlobalVariable* getOrCreateInterfaceTable(llvm::Module* mod, const std::string& type, const std::string& iface);
std::vector<llvm::GlobalVariable*>& globalDtorList();

static const char* const kGlobalDtorsName = "__omni_global_dtors";

// The function both `main` wrappers call. Declared when the call is emitted, given its body by fillGlobalDtors.
static llvm::Function* getGlobalDtorsFunction(llvm::Module* mod, llvm::LLVMContext& ctx) {
    if (auto* f = mod->getFunction(kGlobalDtorsName)) return f;
    return llvm::Function::Create(llvm::FunctionType::get(llvm::Type::getVoidTy(ctx), false),
                                  llvm::Function::InternalLinkage, kGlobalDtorsName, mod);
}
void fillGlobalDtors(llvm::Module* mod, llvm::LLVMContext& ctx);

// Step 6c/6e: defines the initializer of every vtable global created so far in `mod` (abstract slot = null). Called from
// IRGenerator::finalize() (every mode, JIT included) and addMainFunction(); filled globals are skipped, so a second call is a no-op.
void fillGlobalDtors(llvm::Module* mod, llvm::LLVMContext& ctx);
void fillVTables(llvm::Module* mod, llvm::LLVMContext& ctx);

namespace {

// Looks for a library file under <cwd>/dependencies (recursively) when the given path
// does not exist as written. Matches on the file name, so a bare 'glfw3.dll' (e.g. a name
// derived from a header stem) finds dependencies/glfw/.../lib-mingw-w64/glfw3.dll.
// Returns an empty string if the path already exists or nothing was found.
std::string findLibraryInDependencies(const std::string& libPath, bool preferMingw) {
    namespace fs = std::filesystem;
    if (libPath.empty() || libPath == "C") return {};

    std::error_code ec;
    if (fs::exists(libPath, ec)) return {};

    // A relative path such as "dependencies/glfw/.../glfw3.dll" is also tried against the
    // toolchain root (the folder holding standard/), so a shipped bin/ works from any cwd.
    const fs::path tcRoot = Omniscript::toolchainRoot();
    if (!tcRoot.empty() && fs::path(libPath).is_relative()) {
        const fs::path underRoot = tcRoot / libPath;
        if (fs::is_regular_file(underRoot, ec)) return fs::absolute(underRoot, ec).string();
    }

    static std::unordered_map<std::string, std::string> cache;   // avoids re-walking per function
    const std::string key = std::string(preferMingw ? "m|" : "n|") + libPath;
    if (auto it = cache.find(key); it != cache.end()) return it->second;

    auto lower = [](std::string v) {
        std::transform(v.begin(), v.end(), v.begin(),
                       [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
        return v;
    };

    std::string result;
    const std::string wanted = lower(fs::path(libPath).filename().string());

    // Search <cwd>/dependencies first, then <toolchain root>/dependencies.
    std::vector<fs::path> roots{ fs::current_path(ec) / "dependencies" };
    if (!tcRoot.empty() && tcRoot / "dependencies" != roots[0]) roots.push_back(tcRoot / "dependencies");

    for (const fs::path& root : roots) {
    if (!result.empty()) break;
    if (!wanted.empty() && fs::is_directory(root, ec)) {
        int bestScore = -1;
        fs::recursive_directory_iterator it(root, fs::directory_options::skip_permission_denied, ec), end;
        for (; !ec && it != end; it.increment(ec)) {
            std::error_code fec;
            if (!it->is_regular_file(fec)) continue;
            if (lower(it->path().filename().string()) != wanted) continue;

            const std::string cand = fs::absolute(it->path(), fec).string();
            // Prefer MinGW builds when targeting Windows (the JIT/AOT triple is windows-gnu).
            const int score = (preferMingw && lower(cand).find("mingw") != std::string::npos) ? 1 : 0;
            if (result.empty() || score > bestScore || (score == bestScore && cand.size() < result.size())) {
                result = cand;
                bestScore = score;
            }
        }
    }
    }

    cache[key] = result;
    return result;
}

// True for a library given by bare file name only ("vulkan-1.dll", "libvulkan.so.1",
// "libvulkan.dylib"), i.e. no directory part. Such names are not looked up on disk by us;
// the OS loader (LoadLibrary on Windows, dlopen on Linux/macOS) resolves them through its
// normal search path (System32, PATH, LD_LIBRARY_PATH, /usr/lib, ...).
bool isBareLibraryName(const std::string& libPath) {
    if (libPath.empty() || libPath == "C") return false;
    return libPath.find_first_of("/\\:") == std::string::npos;
}

// Human-readable target name for diagnostics.
const char* targetOSDisplayName(TargetOS os) {
    switch (os) {
        case TargetOS::Windows:     return "windows";
        case TargetOS::Linux:       return "linux";
        case TargetOS::FreeBSD:     return "freebsd";
        case TargetOS::Android:     return "android";
        case TargetOS::MacOS:       return "macos";
        case TargetOS::iOS:         return "ios";
        case TargetOS::WebAssembly: return "webassembly";
        default:                    return "this target";
    }
}

// True when code for `target` can run inside this compiler process, i.e. when loading a
// library into the host process (LoadLibrary/dlopen) is meaningful. For a cross target it
// never is: the library belongs to the target's linker, not to the host loader.
bool targetRunsOnHost(TargetOS target) {
#if defined(_WIN32)
    return target == TargetOS::Windows;
#elif defined(__APPLE__)
    return target == TargetOS::MacOS;
#elif defined(__linux__)
    return target == TargetOS::Linux;
#else
    (void)target;
    return false;
#endif
}

} // anonymous namespace

DebugTypeHint makeDebugTypeHint(const std::shared_ptr<Type>& type);   // IRGenAssignmentsAndGetters.cpp

// Rule 4: inside `safe`, the address of a local must not be returned, or stored outside the frame.
static void checkLocalEscapes(llvm::Function* fn, const FileSpan& span) {
    std::unordered_set<const llvm::Value*> holds;   // local slots that contain a local's address
    std::unordered_set<const llvm::Value*> active;
    std::function<bool(llvm::Value*)> isLocal;
    auto base = [](llvm::Value* p) {
        while (true) {
            if (auto* g = llvm::dyn_cast<llvm::GEPOperator>(p)) p = g->getPointerOperand();
            else if (auto* c = llvm::dyn_cast<llvm::CastInst>(p)) p = c->getOperand(0);
            else return p;
        }
    };
    isLocal = [&](llvm::Value* v) -> bool {
        v = base(v);
        if (llvm::isa<llvm::AllocaInst>(v)) return true;
        if (!active.insert(v).second) return false;
        bool result = false;
        if (auto* l = llvm::dyn_cast<llvm::LoadInst>(v)) {
            if (l->getType()->isPointerTy() || l->getType()->isAggregateType())
                result = holds.count(base(l->getPointerOperand())) > 0;
        } else if (auto* iv = llvm::dyn_cast<llvm::InsertValueInst>(v)) {
            result = isLocal(iv->getAggregateOperand()) || isLocal(iv->getInsertedValueOperand());
        } else if (llvm::isa<llvm::PHINode>(v) || llvm::isa<llvm::SelectInst>(v)) {
            for (llvm::Value* op : llvm::cast<llvm::Instruction>(v)->operands())
                if (!op->getType()->isIntegerTy(1) && isLocal(op)) { result = true; break; }
        }
        active.erase(v);
        return result;
    };

    for (bool changed = true; changed;) {
        changed = false;
        for (llvm::BasicBlock& bb : *fn)
            for (llvm::Instruction& i : bb)
                if (auto* s = llvm::dyn_cast<llvm::StoreInst>(&i)) {
                    llvm::Value* dst = base(s->getPointerOperand());
                    if (llvm::isa<llvm::AllocaInst>(dst) && isLocal(s->getValueOperand()) && holds.insert(dst).second)
                        changed = true;
                }
    }

    for (llvm::BasicBlock& bb : *fn)
        for (llvm::Instruction& i : bb) {
            const char* how = nullptr;
            if (auto* r = llvm::dyn_cast<llvm::ReturnInst>(&i)) {
                if (r->getReturnValue() && isLocal(r->getReturnValue())) how = "returned";
            } else if (auto* s = llvm::dyn_cast<llvm::StoreInst>(&i)) {
                if (isLocal(s->getValueOperand()) && !isLocal(s->getPointerOperand())) how = "stored outside the function's frame";
            }
            if (how) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "The address of a local is " + std::string(how) + " in '" + fn->getName().str() +
                    "'; it would outlive the local (not allowed inside `safe`)",
                    "To resolve this:\n1. Return or store a copy of the value\n2. Or let the caller pass in the storage",
                    span);
                return;
            }
        }
}

} // namespace Omniscript
