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

// The vtable global of `cls` in `mod` (declaration only until fillVTables defines its initializer); nullptr when `cls`
// has no vtable. Used by constructors (vptr store) and by global instances (constant initializer).
llvm::GlobalVariable* getOrCreateVTableGlobal(llvm::Module* mod, const std::string& cls) {
    auto sit = classVTableSlots().find(cls);
    if (!mod || sit == classVTableSlots().end() || sit->second.empty()) return nullptr;
    llvm::GlobalVariable*& gv = vtableGlobals()[{ mod, cls }];
    if (!gv) {
        auto* arrTy = llvm::ArrayType::get(llvm::PointerType::getUnqual(mod->getContext()), sit->second.size());
        gv = new llvm::GlobalVariable(*mod, arrTy, true, llvm::GlobalValue::ExternalLinkage, nullptr, "vtable." + cls);
    }
    return gv;
}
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

llvm::GlobalVariable* getOrCreateInterfaceTable(llvm::Module* mod, const std::string& type, const std::string& iface) {
    if (!mod) return nullptr;
    llvm::GlobalVariable*& gv = interfaceTableGlobals()[{ mod, type + "|" + iface }];
    if (!gv) {
        auto* arrTy = llvm::ArrayType::get(llvm::PointerType::getUnqual(mod->getContext()), interfaceMethodCount(iface));
        gv = new llvm::GlobalVariable(*mod, arrTy, true, llvm::GlobalValue::ExternalLinkage, nullptr, "itable." + type + "." + iface);
    }
    return gv;
}

void IRGenerator::createEntryFunction() {
    DEBUG_LOG("creating the entry function '__top_level'.");
    // CHANGE: Always create __top_level__ as returning i32 (process exit code)
    llvm::FunctionType* funcType = llvm::FunctionType::get(
        llvm::Type::getInt32Ty(*Context), 
        false  // no parameters
    );
    
    llvm::Function* entryFunc = llvm::Function::Create(
        funcType,
        llvm::Function::ExternalLinkage,
        "__top_level__",
        Module.get()
    );
    
    // Set function attributes based on configuration
    if (configs.mode != CompileMode::JIT) {
        if (configs.security.enableStackProtection) {
            // entryFunc->addFnAttr(llvm::Attribute::StackProtectReq);
        }
    }
    
     if (configs.optimization.level == 0) {
        entryFunc->addFnAttr(llvm::Attribute::OptimizeForSize);     
    }
    
    // Create entry basic block
    llvm::BasicBlock* entry = llvm::BasicBlock::Create(*Context, "entry", entryFunc);
    Builder->SetInsertPoint(entry);
}

// Top-level objects, in declaration order (filled by assignVariable); destroyed in reverse when the program ends.
std::vector<llvm::GlobalVariable*>& globalDtorList() {
    static std::vector<llvm::GlobalVariable*> v;
    return v;
}

static const char* const kGlobalDtorsName = "__omni_global_dtors";

// The function both `main` wrappers call. Declared when the call is emitted, given its body by fillGlobalDtors.
static llvm::Function* getGlobalDtorsFunction(llvm::Module* mod, llvm::LLVMContext& ctx) {
    if (auto* f = mod->getFunction(kGlobalDtorsName)) return f;
    return llvm::Function::Create(llvm::FunctionType::get(llvm::Type::getVoidTy(ctx), false),
                                  llvm::Function::InternalLinkage, kGlobalDtorsName, mod);
}

void fillGlobalDtors(llvm::Module* mod, llvm::LLVMContext& ctx) {
    llvm::Function* fn = mod->getFunction(kGlobalDtorsName);
    if (!fn || !fn->empty()) return;   // nobody calls it, or already filled
    llvm::IRBuilder<> b(llvm::BasicBlock::Create(ctx, "entry", fn));
    // After an uncaught throw the error flag is still set and a destructor would return early: run none.
    if (llvm::GlobalVariable* flag = mod->getNamedGlobal("__omni_err_flag")) {
        llvm::BasicBlock* skip = llvm::BasicBlock::Create(ctx, "uncaught", fn);
        llvm::BasicBlock* run = llvm::BasicBlock::Create(ctx, "run", fn);
        b.CreateCondBr(b.CreateICmpNE(b.CreateLoad(b.getInt8Ty(), flag), b.getInt8(0)), skip, run);
        b.SetInsertPoint(skip);
        b.CreateRetVoid();
        b.SetInsertPoint(run);
    }
    auto& globals = globalDtorList();
    for (size_t i = globals.size(); i-- > 0;) {
        llvm::GlobalVariable* gv = globals[i];
        if (gv->getParent() != mod) continue;
        auto* st = llvm::dyn_cast<llvm::StructType>(gv->getValueType());
        if (!st || !st->hasName()) continue;
        const std::string prefix = st->getName().str() + ".destructor";
        for (llvm::Function& f : mod->functions()) {
            if (f.arg_size() == 1 && f.getName().starts_with(prefix)) { b.CreateCall(&f, { gv }); break; }
        }
    }
    b.CreateRetVoid();
}

// Step 6c/6e: defines the initializer of every vtable global created so far in `mod` (abstract slot = null). Called from
// IRGenerator::finalize() (every mode, JIT included) and addMainFunction(); filled globals are skipped, so a second call is a no-op.
void fillGlobalDtors(llvm::Module* mod, llvm::LLVMContext& ctx);

void fillVTables(llvm::Module* mod, llvm::LLVMContext& ctx) {
    if (!mod) return;
    fillGlobalDtors(mod, ctx);   // same timing as the vtables: every global and destructor exists by now
    for (auto& entry : interfaceTableGlobals()) {   // C2a
        llvm::GlobalVariable* gv = entry.second;
        if (entry.first.first != mod || !gv || gv->hasInitializer()) continue;
        const std::string& key = entry.first.second;
        const size_t bar = key.find('|');
        if (bar == std::string::npos) continue;
        const std::string typeName = key.substr(0, bar), ifaceName = key.substr(bar + 1);
        auto* arrTy = llvm::cast<llvm::ArrayType>(gv->getValueType());
        llvm::Constant* nullPtr = llvm::ConstantPointerNull::get(llvm::PointerType::getUnqual(ctx));
        std::vector<llvm::Constant*> elems;
        for (size_t slot = 0; slot < arrTy->getNumElements(); ++slot) {
            const std::string impl = interfaceSlotImplName(typeName, ifaceName, slot);
            llvm::Function* fn = impl.empty() ? nullptr : mod->getFunction(impl);
            if (!fn) {
                console.reportWarning("interface table of '" + typeName + "' for '" + ifaceName + "': slot " + std::to_string(slot) +
                                      " has no generated implementation" + (impl.empty() ? std::string(" (conformance did not record one)") : " ('" + impl + "')"), FileSpan{});
            }
            elems.push_back(fn ? static_cast<llvm::Constant*>(fn) : nullPtr);
        }
        gv->setInitializer(llvm::ConstantArray::get(arrTy, elems));
        gv->setConstant(true);
    }
    for (auto& entry : vtableGlobals()) {
        llvm::GlobalVariable* gv = entry.second;
        if (entry.first.first != mod || !gv || gv->hasInitializer()) continue;
        auto sit = classVTableSlots().find(entry.first.second);
        if (sit == classVTableSlots().end()) continue;
        auto* arrTy = llvm::cast<llvm::ArrayType>(gv->getValueType());
        llvm::Constant* nullPtr = llvm::ConstantPointerNull::get(llvm::PointerType::getUnqual(ctx));
        std::vector<llvm::Constant*> elems;
        auto kit = classVTableKeys().find(entry.first.second);
        for (size_t slotIdx = 0; slotIdx < sit->second.size(); ++slotIdx) {
            const std::string& impl = sit->second[slotIdx];
            llvm::Function* fn = impl.empty() ? nullptr : mod->getFunction(impl);
            // Methods are emitted under a mangled name, "<Class>.<method>(<param types>)": match `<impl>(` with the
            // right parameter count (the key is "method/paramCount"; `this` is one more parameter).
            if (!fn && !impl.empty() && kit != classVTableKeys().end() && slotIdx < kit->second.size()) {
                const std::string& key = kit->second[slotIdx];
                const size_t slash = key.rfind('/');
                const size_t wantArgs = (slash == std::string::npos ? 0 : static_cast<size_t>(std::stoul(key.substr(slash + 1)))) + 1;
                const std::string prefix = impl + "(";
                for (llvm::Function& cand : mod->functions()) {
                    if (cand.arg_size() == wantArgs && cand.getName().starts_with(prefix)) { fn = &cand; break; }
                }
            }
            // Step 6e: destructors are emitted with a mangled suffix (see findDestructor): match `<Class>.destructor*`.
            static const std::string kDtorSuffix = ".destructor";
            if (!fn && impl.size() > kDtorSuffix.size() &&
                impl.compare(impl.size() - kDtorSuffix.size(), kDtorSuffix.size(), kDtorSuffix) == 0) {
                for (llvm::Function& cand : mod->functions()) {
                    if (cand.arg_size() == 1 && cand.getName().starts_with(impl)) { fn = &cand; break; }
                }
            }
            if (!impl.empty() && !fn) {
                console.reportWarning("vtable of '" + entry.first.second + "': method function '" + impl + "' was not generated", FileSpan{});
            }
            elems.push_back(fn ? static_cast<llvm::Constant*>(fn) : nullPtr);
        }
        if (elems.size() != arrTy->getNumElements()) continue;
        gv->setInitializer(llvm::ConstantArray::get(arrTy, elems));
        gv->setConstant(true);
    }
}

// Generates a main function if none exists, ensuring no recursion
void IRGenerator::addMainFunction() {
    if (!Module) return;

    // Step 6c: every method function exists now, so the vtable initializers can be filled (abstract slot = null).
    fillVTables(Module.get(), *Context);

    // Get or create the top-level function
    llvm::Function* topFunc = Module->getFunction("__top_level__");
    if (!topFunc) {
        // CHANGE: Fallback creation uses i32
        llvm::FunctionType* topType = 
            llvm::FunctionType::get(llvm::Type::getInt32Ty(*Context), false);
        topFunc = llvm::Function::Create(topType, 
                                       llvm::Function::ExternalLinkage, 
                                       "__top_level__", 
                                       Module.get());
        llvm::BasicBlock* topEntry = llvm::BasicBlock::Create(*Context, "entry", topFunc);
        Builder->SetInsertPoint(topEntry);
        // CHANGE: Return 0 by default
        Builder->CreateRet(Builder->getInt32(0));
    }

    // Create main with the simplest valid signature (main(void))
    llvm::Type* intType = llvm::Type::getInt32Ty(*Context);
    llvm::FunctionType* mainType = 
        llvm::FunctionType::get(intType, false);  // int main(void)
    
    llvm::Function* mainFn = llvm::Function::Create(mainType,
                                                  llvm::Function::ExternalLinkage,
                                                  "main",
                                                  Module.get());
    
    // Create function body
    llvm::BasicBlock* mainEntry = llvm::BasicBlock::Create(*Context, "entry", mainFn);
    Builder->SetInsertPoint(mainEntry);
    
    // Windows opens stdin/stdout/stderr in text mode, which turns every '\n' written into '\r\n'.
    // That corrupts records containing embedded newlines (grep -z). Force binary mode like GNU tools do.
    if (configs.resolveTargetOS() == TargetOS::Windows) {
        llvm::Type* i32 = llvm::Type::getInt32Ty(*Context);
        llvm::FunctionCallee setMode = Module->getOrInsertFunction(
            "_setmode", llvm::FunctionType::get(i32, {i32, i32}, false));
        for (int fd = 0; fd <= 2; ++fd) {
            Builder->CreateCall(setMode, {Builder->getInt32(fd), Builder->getInt32(0x8000)}); // _O_BINARY
        }
    }

    // CHANGE: Call the top-level function and return its result
    llvm::Value* topLevelResult = Builder->CreateCall(topFunc);
    {
        // A throw nothing caught leaves __omni_err_flag set when the top level returns: say so, exit 1.
        llvm::Type* i32 = llvm::Type::getInt32Ty(*Context);
        llvm::GlobalVariable* flag = errorGlobal("__omni_err_flag", Builder->getInt8Ty());
        llvm::Value* raised = Builder->CreateICmpNE(Builder->CreateLoad(Builder->getInt8Ty(), flag), Builder->getInt8(0));
        llvm::BasicBlock* uncaught = llvm::BasicBlock::Create(*Context, "uncaught", mainFn);
        llvm::BasicBlock* clean = llvm::BasicBlock::Create(*Context, "clean", mainFn);
        Builder->CreateCondBr(raised, uncaught, clean);
        Builder->SetInsertPoint(uncaught);
        const std::string msg = "error: uncaught exception (a throw had no matching catch)\n";
        llvm::Value* text = Builder->CreateGlobalString(msg, "uncaught.msg");
        llvm::FunctionCallee writeFn = Module->getOrInsertFunction(
            configs.resolveTargetOS() == TargetOS::Windows ? "_write" : "write",
            llvm::FunctionType::get(i32, {i32, llvm::PointerType::getUnqual(*Context), i32}, false));
        Builder->CreateCall(writeFn, {Builder->getInt32(2), text, Builder->getInt32(static_cast<uint32_t>(msg.size()))});
        Builder->CreateRet(Builder->getInt32(1));
        Builder->SetInsertPoint(clean);
    }
    // Only on the clean path: with the error flag still set, a destructor would return after its first call.
    Builder->CreateCall(getGlobalDtorsFunction(Module.get(), *Context));
    fillGlobalDtors(Module.get(), *Context);
    Builder->CreateRet(topLevelResult);
    
    // Verify the top-level function doesn't call main
    for (auto &BB : *topFunc) {
        for (auto &I : BB) {
            if (auto *Call = llvm::dyn_cast<llvm::CallInst>(&I)) {
                if (Call->getCalledFunction() == mainFn) {
                    console.reportError(Console::SEMANTIC_ERROR, "__top_level__ calls main()", FileSpan{});
                    mainFn->eraseFromParent();  // Remove the invalid main
                    return;
                }
            }
        }
    }
}

llvm::Function* IRGenerator::getOrCreateGlobalInitFunction() {
    const char* initName = "__top_level__";
    
    // First check if function already exists
    if (auto* existing = Module->getFunction(initName)) {
        return existing;
    }

    // CHANGE: Function type is i32 -> i32
    auto* funcType = llvm::FunctionType::get(
        Builder->getInt32Ty(), 
        false
    );

    // Create the function
    auto* func = llvm::Function::Create(
        funcType,
        llvm::Function::InternalLinkage,
        initName,
        Module.get()
    );

    // Create entry block
    auto* entry = llvm::BasicBlock::Create(
        Module->getContext(), 
        "entry", 
        func
    );

    Builder->SetInsertPoint(entry);
    // CHANGE: Return 0 by default
    Builder->CreateRet(Builder->getInt32(0));

    // Get or create `llvm.global_ctors`
    llvm::GlobalVariable* globalCtors = Module->getNamedGlobal("llvm.global_ctors");
    
    llvm::StructType* ctorStructType = llvm::StructType::get(
        Builder->getInt32Ty(), // Priority
        func->getType(),       // Function pointer
        llvm::PointerType::getUnqual(Module->getContext()) // Data
    );

    llvm::Constant* ctorEntry = llvm::ConstantStruct::get(
        ctorStructType,
        {
            llvm::ConstantInt::get(Builder->getInt32Ty(), 0), // Priority = 0
            func,                                            // Function pointer
            llvm::Constant::getNullValue(
                llvm::PointerType::getUnqual(Module->getContext())
            ) // Data (nullptr)
        }
    );

    // If `llvm.global_ctors` exists, append the new function
    if (globalCtors) {
        auto* arrayType = llvm::dyn_cast<llvm::ArrayType>(globalCtors->getValueType());
        size_t existingSize = arrayType->getNumElements();
        
        std::vector<llvm::Constant*> ctorEntries;

        auto* existingInit = llvm::dyn_cast<llvm::ConstantArray>(globalCtors->getInitializer());
        for (size_t i = 0; i < existingSize; ++i) {
            ctorEntries.push_back(existingInit->getOperand(i));
        }

        // Add new constructor
        ctorEntries.push_back(ctorEntry);

        auto* newArrayType = llvm::ArrayType::get(ctorStructType, ctorEntries.size());
        auto* newInit = llvm::ConstantArray::get(newArrayType, ctorEntries);

        // Replace global variable with updated initializer
        globalCtors->setInitializer(newInit);
    } else {
        // If `llvm.global_ctors` doesn't exist, create it
        auto* arrayType = llvm::ArrayType::get(ctorStructType, 1);
        auto* globalCtorVar = new llvm::GlobalVariable(
            *Module,
            arrayType,
            false,
            llvm::GlobalValue::AppendingLinkage,
            llvm::ConstantArray::get(arrayType, {ctorEntry}),
            "llvm.global_ctors"
        );

        globalCtorVar->setAlignment(llvm::Align(8));
    }

    return func;
}

llvm::Value* IRGenerator::createCall(
    const std::string& callee,
    std::vector<llvm::Value*>& args,
    llvm::BasicBlock* activeBlock
) {
    return createCall(callee, args, "");
}

llvm::Value* IRGenerator::createCall(
    const std::string& callee,
    std::vector<llvm::Value*>& args,
    const std::string& functionTypeName
) {
    // Get the current function properly
    llvm::Function* currentFn = Builder->GetInsertBlock() ? 
        Builder->GetInsertBlock()->getParent() : nullptr;

    // Prevent recursive calls from __top_level__ to main
    if (currentFn && currentFn->getName() == "__top_level__" && 
        (callee == "main" || callee == "__main")) {
        console.reportWarning("⚠️  Invalid call to main() from __top_level__\n"
            "┌──────────────────────────────────────────────────────────┐\n"
            "│ The compiler automatically generates a main() function   │\n"
            "│ that calls __top_level__.                                │\n"
            "│                                                          │\n"
            "│ Do not call main() manually from __top_level__ as this   │\n"
            "│ would create infinite recursion.                         │\n"
            "│                                                          │\n"
            "│ Solution: Remove this call to main() - your program      |\n"
            "│ entry point is already handled automatically.            │\n"
            "└──────────────────────────────────────────────────────────┘\n", FileSpan{});
        return Builder->getInt32(0);  // Return dummy value instead of nullptr
    }

    // 1. Find the callable value
    llvm::Value* funcValue = nullptr;
    bool isDynamicFunction = !functionTypeName.empty();
    
    if (auto* moduleFunc = Module->getFunction(callee)) {
        funcValue = moduleFunc;
    } else if (auto* globalVar = Module->getGlobalVariable(callee)) {
        funcValue = globalVar;
    } else if (auto* value = activeScope->get(callee)) {
        funcValue = value;
    } else {
        console.reportError(Console::SEMANTIC_ERROR, "Callable '" + callee + "' not found", FileSpan{});
        return nullptr;
    }

    // 2. Determine the function type
    llvm::FunctionType* funcType = nullptr;
    
    if (auto* func = llvm::dyn_cast<llvm::Function>(funcValue)) {
        funcType = func->getFunctionType();
    }
    else if (funcValue->getType()->isPointerTy()) {
        // Function pointer case - we need to check if it points to a function
        if (auto* funcPtrType = llvm::dyn_cast<llvm::PointerType>(funcValue->getType())) {
            // For opaque pointers, we need the function type from elsewhere
            if (!functionTypeName.empty()) {
                llvm::Type* fnPtrTargetType = activeScope->getType("*" + functionTypeName);
                if (!fnPtrTargetType) fnPtrTargetType = activeScope->getType("*" + callee);
                if (auto* type = fnPtrTargetType) {
                    if (auto* ft = llvm::dyn_cast<llvm::FunctionType>(type)) {
                        funcType = ft;
                    }
                    else {
                        console.reportError(Console::TYPE_ERROR, "Type '" + functionTypeName + "' is not a function type", FileSpan{});
                        return nullptr;
                    }
                }
                else {
                    console.reportError(Console::TYPE_ERROR, "Unknown type '" + functionTypeName + "'", FileSpan{});
                    return nullptr;
                }
            }
            else {
                // With opaque pointers, we can't get the pointee type, so we need explicit type info
                console.reportError(Console::TYPE_ERROR, "Function pointer call requires explicit type for '" + callee + "'", FileSpan{});
                return nullptr;
            }
        }
    }
    else if (!functionTypeName.empty()) {
        if (auto* type = activeScope->getType("*" + functionTypeName)) {
            if (auto* ft = llvm::dyn_cast<llvm::FunctionType>(type)) {
                funcType = ft;
            } else {
                console.reportError(Console::TYPE_ERROR, "Type '" + functionTypeName + "' is not a function type", FileSpan{});
                return nullptr;
            }
        } else {
            console.reportError(Console::TYPE_ERROR, "Unknown type '" + functionTypeName + "'", FileSpan{});
            return nullptr;
        }
    }
    else {
        console.reportError(Console::TYPE_ERROR, "Untyped function pointer call to '" + callee + "'", FileSpan{});
        return nullptr;
    }

    // Closures: a nested function that captures variables takes the creator's env as a hidden first argument.
    if (auto* calleeFn = llvm::dyn_cast<llvm::Function>(funcValue)) {
        auto ci = closureInfo_.find(calleeFn);
        if (ci != closureInfo_.end()) {
            args.insert(args.begin(), ci->second.env);
        }
    }

    // 3. Validate arguments
    bool isVarArg = funcType->isVarArg();
    size_t fixedParams = funcType->getNumParams();
    
    if (!isVarArg && args.size() != fixedParams) {
        console.reportError(Console::TYPE_ERROR, "Argument count mismatch for '" + callee + "'", FileSpan{});
        return nullptr;
    }

    // 4. Cast arguments if needed
    for (size_t i = 0; i < std::min(args.size(), fixedParams); ++i) {
        // closure(T) => R parameter: a function name (plain fn or capturing local function) becomes { code, env }.
        if (funcType->getParamType(i) == closureStructType()) {
            if (auto* argFn = llvm::dyn_cast<llvm::Function>(args[i])) {
                args[i] = makeClosureValue(argFn);
                if (!args[i]) return nullptr;
            }
        }
        // A struct passed by value that has a destructor must not be copied bit by bit (two owners of one
        // resource). The argument arrives either as the object's address (aggregates evaluate to their
        // address) or as a value loaded from a variable's slot (getVariable loads); both name the source.
        if (auto* st = llvm::dyn_cast<llvm::StructType>(funcType->getParamType(i)); st && st->hasName()) {
            llvm::Value* srcPtr = nullptr;
            if (args[i]->getType()->isPointerTy()) {
                srcPtr = args[i];
            } else if (args[i]->getType() == st) {
                if (auto* ld = llvm::dyn_cast<llvm::LoadInst>(args[i])) srcPtr = ld->getPointerOperand();
            }
            if (srcPtr && findDestructor(st->getName().str())) {
                const bool isTemporary = srcPtr->getName().starts_with("__anonymous_") ||
                                         srcPtr->getName().starts_with("__ctor_tmp_");
                if (llvm::Function* copyCtor = findCopyConstructor(st->getName().str())) {
                    if (isTemporary) {
                        unregisterDtorLocal(srcPtr);   // moved into the callee, which destroys it
                    } else {
                        llvm::Function* fn = Builder->GetInsertBlock()->getParent();
                        llvm::IRBuilder<> entry(&fn->getEntryBlock(), fn->getEntryBlock().begin());
                        llvm::AllocaInst* copy = entry.CreateAlloca(st, nullptr, "byval.copy");
                        Builder->CreateStore(llvm::Constant::getNullValue(st), copy);
                        Builder->CreateCall(copyCtor, { copy, srcPtr });
                        // Pass the copy in the same form the argument had; the callee destroys it.
                        args[i] = args[i]->getType()->isPointerTy()
                            ? static_cast<llvm::Value*>(copy)
                            : Builder->CreateLoad(st, copy, "byval.arg");
                    }
                } else if (!isTemporary) {
                    // Two owners of one resource (double free): not allowed. Moves (temporaries) and structs with a
                    // copy constructor are handled above; everything else must pass a pointer.
                    console.reportError(
                        Console::SEMANTIC_ERROR,
                        "'" + st->getName().str() + "' has a destructor: passing it by value would copy it bit by bit "
                        "and destroy it twice. "
                        "Define a copy constructor (`constructor(o: " + st->getName().str() + "&)`) or pass a pointer.",
                        FileSpan{});
                    return nullptr;
                }
            }
        }
        if (args[i]->getType() != funcType->getParamType(i)) {
            args[i] = generateCast(args[i], funcType->getParamType(i));
            if (!args[i]) {
                console.reportError(Console::TYPE_ERROR, "Argument " + std::to_string(i) + " type mismatch", FileSpan{});
                return nullptr;
            }
        }
    }

    // 5. Create the call
    llvm::CallInst* call = nullptr;
    
    if (auto* func = llvm::dyn_cast<llvm::Function>(funcValue)) {
        call = Builder->CreateCall(func, args);
    } else {
        llvm::Value* loadedFuncPtr = nullptr;
        
        if (auto* globalVar = llvm::dyn_cast<llvm::GlobalVariable>(funcValue)) {
            loadedFuncPtr = Builder->CreateLoad(
                llvm::PointerType::getUnqual(Module->getContext()), 
                globalVar
            );
        } else if (auto* localVar = llvm::dyn_cast<llvm::AllocaInst>(funcValue)) {
            if (localVar->getAllocatedType() == closureStructType()) {
                // closure(T) => R: load { code, env }, call code(env, args...)
                llvm::Value* pair = Builder->CreateLoad(closureStructType(), localVar, "closure.val");
                loadedFuncPtr = Builder->CreateExtractValue(pair, {0}, "closure.code");
                llvm::Value* env = Builder->CreateExtractValue(pair, {1}, "closure.env");
                std::vector<llvm::Type*> withEnv;
                withEnv.push_back(llvm::PointerType::getUnqual(Module->getContext()));
                for (llvm::Type* pt : funcType->params()) withEnv.push_back(pt);
                funcType = llvm::FunctionType::get(funcType->getReturnType(), withEnv, funcType->isVarArg());
                args.insert(args.begin(), env);
            } else
            // Function pointer stored in a local variable
            loadedFuncPtr = Builder->CreateLoad(
                llvm::PointerType::getUnqual(Module->getContext()), 
                localVar
            );
        } else {
            loadedFuncPtr = funcValue;
        }
        
        call = Builder->CreateCall(funcType, loadedFuncPtr, args);
    }

    emitErrorCheckAfterCall(call);   // a callee may have thrown (see IRGenTry.cpp)
    return call;
}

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
                FileSpan{});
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

    // Enhanced resolver selection logic
    auto tryAddResolver = [&](const std::string& libPath, auto&& resolverFactory) -> ExternalFunctionResolver* {
        if (resolvers.find(libPath) == resolvers.end()) {
            try {
                addExternalResolver(libPath, resolverFactory());
            } catch (const std::exception& e) {
                console.reportError(Console::SEMANTIC_ERROR, "Failed to add resolver for " + libPath + ": " + e.what(), FileSpan{});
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
        if (lastDot != std::string::npos && (lastSlashInOutput == std::string::npos || lastDot > lastSlashInOutput)) {
            // outputPath contains a filename, extract directory
            if (lastSlashInOutput != std::string::npos) {
                outputDir = outputDir.substr(0, lastSlashInOutput);
            } else {
                outputDir = ".";
            }
        }
        
        // Create output directory if it doesn't exist
        if (!createDirectoryRecursive(outputDir)) {
            console.reportError(Console::IO_ERROR, "Failed to create output directory: " + outputDir, FileSpan{});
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
                console.reportError(Console::IO_ERROR, "Failed to open source DLL: " + dllPath, FileSpan{});
                return dllPath;
            }
            
            std::ofstream dest(destPath, std::ios::binary);
            if (!dest.is_open()) {
                console.reportError(Console::IO_ERROR, "Failed to create destination DLL: " + destPath, FileSpan{});
                return dllPath;
            }
            
            dest << src.rdbuf();
            src.close();
            dest.close();
            
            if (configs.diagnostics.verbose) console.info("Copied DLL: " + dllPath + " -> " + destPath);
            return destPath;
            
        } catch (const std::exception& e) {
            console.reportError(Console::IO_ERROR, "Failed to copy DLL " + dllPath + " to " + destPath + ": " + e.what(), FileSpan{});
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
                console.reportError(Console::IO_ERROR, "Failed to delete unused DLL " + destPath + ": " + e.what(), FileSpan{});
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
                                     FileSpan{});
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
                console.reportError(Console::LINK_ERROR, "Symbol '" + externName + "' not found in static library: " + genericStatic, FileSpan{});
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
                FileSpan{});
            return nullptr;
        }
        console.reportError(Console::LINK_ERROR, "Failed to resolve external function: " + externName + 
                     " (searched in static: '" + genericStatic + 
                     "', dynamic: '" + genericDynamic + "')" +
                     (targetOS != TargetOS::Windows
                          ? std::string("; target is ") + targetOSDisplayName(targetOS) +
                            ", and the declaration may be Windows-only"
                          : std::string()),
                     FileSpan{});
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

llvm::Function* IRGenerator::createFunction(
    const std::string& name,
    std::vector<std::shared_ptr<Expression>>& body,
    llvm::Type* returnType,
    std::vector<std::shared_ptr<Expression>>& params,
    std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>> scope,
    bool isVarArg
) {
    llvm::Function* function = registerFunction(name, returnType, params, scope, isVarArg);
    if (!function) {
        return nullptr; // a parameter or return type failed to resolve (already reported)
    }
    
    // Generate function body
    generateFunctionBody(name, function, params, body, scope);

    return function;
}

llvm::Function* IRGenerator::registerFunction(
    const std::string& name,
    llvm::Type* returnType,
    std::vector<std::shared_ptr<Expression>>& params,
    std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>> scope,
    bool isVarArg
) {
    DEBUG_LOG("Creating function: " + name + " with parameter size " + std::to_string(params.size()));

    if (!returnType) {
        console.reportError(Console::TYPE_ERROR, "Cannot create function '" + name + "': unresolved return type", FileSpan{});
        return nullptr;
    }
    
    // Create function type
    std::vector<llvm::Type*> paramTypes;
    for (int i = 0; i < params.size(); i++) {
        auto& param = params[i];
        auto type = param->getType();
        auto llvmType = resolveLLVMType(type);
        // A bare function type is not first-class; function-typed parameters are passed as pointers.
        if (llvmType && llvmType->isFunctionTy()) {
            llvmType = llvm::PointerType::getUnqual(*Context);
        }
        if (!llvmType) {
            console.reportError(Console::TYPE_ERROR, "Cannot create function '" + name + "': unresolved type for parameter '" + param->name + "'", FileSpan{});
            return nullptr;
        }
        auto parameter = std::dynamic_pointer_cast<FunctionInputExpression>(param);
        if (parameter && parameter->isVariadic) {
            llvm::Type* countType = llvm::Type::getInt32Ty(*Context);
            paramTypes.push_back(countType);
            
            std::shared_ptr<Type> intType = resolveType({"int32"});
            auto countParam = std::make_shared<FunctionInputExpression>(parameter->name + "_count", intType);
            params.insert(params.begin() + i, countParam);
            DEBUG_LOG("Resolved parameter type: " + intType->toString() + " to LLVM type: " + debugType(llvmType));
            i++;
        }
        paramTypes.push_back(llvmType);
        
        DEBUG_LOG("Resolved parameter type: " + type->toString() + " to LLVM type: " + debugType(llvmType));
    }

    DEBUG_LOG("Resolved return type LLVM: " + debugType(returnType));

    if (returnType == closureStructType()) {
        console.reportError(Console::SEMANTIC_ERROR,
            "Function '" + name + "' cannot return a closure: a closure points at its creator's stack frame and cannot escape it",
            FileSpan{});
        return nullptr;
    }
    
    llvm::FunctionType* funcType = llvm::FunctionType::get(
        returnType,
        paramTypes,
        isVarArg
    );

    // Create function
    llvm::Function* function = llvm::Function::Create(
        funcType,
        llvm::Function::ExternalLinkage,
        name,
        currentModule
    );

    // Attributes written before `function` (see FunctionAttributes.h).
    if (const auto attrs = functionAttributesFor(name); !attrs.empty()) {
        if (attrs.count("naked")) {
            // No prologue/epilogue: the body is only `asm("...")` and must end the function itself (ret, iretq, ...).
            function->addFnAttr(llvm::Attribute::Naked);
        }
        if (attrs.count("interrupt")) {
            const auto arch = configs.resolveTargetArch();
            const bool x86 = arch == TargetArch::X86_64 || arch == TargetArch::X86_32;
            if (!x86) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "'interrupt' functions are only supported on x86 and x86_64 targets (function '" + name + "')", FileSpan{});
            } else if (!returnType->isVoidTy()) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "An 'interrupt' function must return nothing (function '" + name + "')", FileSpan{});
            } else if (function->arg_size() < 1 || function->arg_size() > 2 || !function->getArg(0)->getType()->isPointerTy()) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "An 'interrupt' function takes (frame: void*) or (frame: void*, error_code: u64): '" + name + "'", FileSpan{});
            } else {
                // x86_intrcc: the first argument is the CPU's interrupt frame, passed byval.
                llvm::Type* word = arch == TargetArch::X86_64 ? llvm::Type::getInt64Ty(*Context) : llvm::Type::getInt32Ty(*Context);
                const unsigned words = arch == TargetArch::X86_64 ? 5 : 3;   // rip cs rflags rsp ss  /  eip cs eflags
                llvm::Type* frameTy = llvm::StructType::get(*Context, std::vector<llvm::Type*>(words, word));
                function->setCallingConv(llvm::CallingConv::X86_INTR);
                function->addParamAttr(0, llvm::Attribute::getWithByValType(*Context, frameTy));
                function->addFnAttr(llvm::Attribute::NoRedZone);   // the CPU pushes the frame under the red zone
            }
        }
    }

    // `T.constructor(this, o: T&)` is the copy constructor: by-value struct arguments are copied through it.
    if (params.size() == 2 && params[1] && params[1]->getType() && params[1]->getType()->isReference()) {
        const size_t ctorPos = name.find(".constructor");
        if (ctorPos != std::string::npos) {
            auto referent = std::dynamic_pointer_cast<UserDefinedType>(params[1]->getType()->getReferencedType());
            if (referent && canonicalTypeName(referent->name) == canonicalTypeName(name.substr(0, ctorPos))) {
                function->addFnAttr("os.copyctor");
            }
        }
    }

    // Set parameter names
    unsigned idx = 0;
    bool foundArgsCount = false;
    for (auto& arg : function->args()) {
        if (idx >= params.size()) {
            console.reportError(Console::SEMANTIC_ERROR, "Parameter index out of bounds: " + std::to_string(idx), FileSpan{});
            break;
        }
        auto& param = params[idx];

        arg.setName(param->name);
        
        if (auto inpt = std::dynamic_pointer_cast<FunctionInputExpression>(param)) {
            // if (inpt->isConstant) {
            //     arg.addAttr(llvm::Attribute::ReadOnly); // <--- Mark as readonly if constant
            // }
            DEBUG_LOG("Setting function argument: " + param->name + 
                    " of kind: " + param->getType()->toString() + 
                    (inpt->isConstant ? " [const]" : ""));
        }
        idx++;
    }

    // Store function in scope
    activeScope->set(name, function);
    DEBUG_LOG("Stored function: " + name + " in scope");

    return function;
}

DebugTypeHint makeDebugTypeHint(const std::shared_ptr<Type>& type);   // IRGenAssignmentsAndGetters.cpp

// ---------------------------------------------------------------------------------------------------------
// Closures v1 (capture by reference, no heap).
// A function declared inside a user function is generated at its creation point (see codegen of
// FunctionExpression). If its body touches allocas of an enclosing function, it is rebuilt with a hidden
// first parameter `ptr env`; env points to an array of the captured allocas' addresses, built in the creator.
// ---------------------------------------------------------------------------------------------------------
void IRGenerator::generateNestedFunction(const std::shared_ptr<FunctionExpression>& func, SymbolTableType scope) {
    llvm::Function* llvmFunc = Module->getFunction(func->mangledName);
    if (currentModule) {
        if (auto* f2 = currentModule->getFunction(func->mangledName)) llvmFunc = f2;
    }
    if (!llvmFunc) {
        console.reportError(Console::SEMANTIC_ERROR,
            "Function not found in module during body generation: " + func->mangledName,
            func->getSpan().start.line > 0 ? func->getSpan() : FileSpan{});
        return;
    }
    if (debugInfo_) debugInfo_->noteFunction(func->mangledName, func->name, func->getSpan());

    generateFunctionBody(func->mangledName, llvmFunc, func->parameters, func->body, scope);

    // generateFunctionBody may have erased/emptied it on an error path
    llvm::Function* generated = Module->getFunction(func->mangledName);
    if (currentModule) {
        if (auto* f2 = currentModule->getFunction(func->mangledName)) generated = f2;
    }
    if (!generated || generated->isDeclaration()) return;
    finishClosure(generated, func->name);
    // finishClosure replaces a capturing function by a rebuilt one with the same name, so `generated` is stale here.
    llvm::Function* rebuilt = currentModule ? currentModule->getFunction(func->mangledName) : nullptr;
    if (!rebuilt) rebuilt = Module->getFunction(func->mangledName);
    auto declared = closureInfo_.find(rebuilt ? rebuilt : generated);
    if (declared != closureInfo_.end()) declared->second.span = func->getSpan();
}

void IRGenerator::finishClosure(llvm::Function* lambda, const std::string& name) {
    // 1. Find the captures: allocas / arguments that belong to another function but are used here.
    std::vector<llvm::Value*> captures;
    std::unordered_set<llvm::Value*> seen;
    bool foreignThis = false;
    for (llvm::BasicBlock& bb : *lambda) {
        for (llvm::Instruction& inst : bb) {
            for (llvm::Value* op : inst.operands()) {
                llvm::Function* owner = nullptr;
                if (auto* a = llvm::dyn_cast<llvm::AllocaInst>(op)) owner = a->getFunction();
                else if (auto* arg = llvm::dyn_cast<llvm::Argument>(op)) {
                    owner = arg->getParent();
                    if (owner && owner != lambda && arg->getName() == "this") foreignThis = true;
                }
                if (owner && owner != lambda && seen.insert(op).second) captures.push_back(op);
            }
        }
    }
    if (captures.empty()) return;   // captures nothing: stays a plain function

    if (foreignThis) {
        console.reportError(Console::SEMANTIC_ERROR,
            "Function '" + name + "' captures 'this' of the enclosing method; closures cannot capture 'this' yet", FileSpan{});
        return;
    }

    llvm::Function* creator = Builder->GetInsertBlock() ? Builder->GetInsertBlock()->getParent() : nullptr;
    if (!creator) {
        console.reportError(Console::SEMANTIC_ERROR, "Closure '" + name + "' has no enclosing function", FileSpan{});
        return;
    }

    llvm::LLVMContext& ctx = *Context;
    llvm::Type* ptrTy = llvm::PointerType::getUnqual(ctx);

    // 2. New function type: (ptr env, original params...)
    llvm::FunctionType* oldFT = lambda->getFunctionType();
    std::vector<llvm::Type*> params;
    params.push_back(ptrTy);
    for (llvm::Type* p : oldFT->params()) params.push_back(p);
    llvm::FunctionType* newFT = llvm::FunctionType::get(oldFT->getReturnType(), params, oldFT->isVarArg());

    const std::string oldName = lambda->getName().str();
    llvm::Function* nf = llvm::Function::Create(newFT, lambda->getLinkage(), "", lambda->getParent());
    nf->setCallingConv(lambda->getCallingConv());
    nf->setAttributes(llvm::AttributeList::get(ctx, lambda->getAttributes().getFnAttrs(),
                                               lambda->getAttributes().getRetAttrs(),
                                               llvm::ArrayRef<llvm::AttributeSet>()));
    if (lambda->hasPersonalityFn()) nf->setPersonalityFn(lambda->getPersonalityFn());
    if (lambda->hasGC()) nf->setGC(lambda->getGC());
    if (auto* sp = lambda->getSubprogram()) { nf->setSubprogram(sp); lambda->setSubprogram(nullptr); }

    // 3. Move the body and rewire the arguments
    nf->splice(nf->begin(), lambda);
    nf->getArg(0)->setName("env");
    for (unsigned i = 0; i < lambda->arg_size(); ++i) {
        llvm::Argument* oa = lambda->getArg(i);
        llvm::Argument* na = nf->getArg(i + 1);
        na->setName(oa->getName());
        oa->replaceAllUsesWith(na);
    }

    // 4. Uses of the old function: recursive calls inside the body get the env; anything else is an escape.
    {
        std::vector<llvm::CallInst*> selfCalls;
        bool badUse = false;
        for (llvm::Use& u : lambda->uses()) {
            auto* ci = llvm::dyn_cast<llvm::CallInst>(u.getUser());
            if (ci && ci->getCalledOperand() == lambda && ci->getFunction() == nf) selfCalls.push_back(ci);
            else badUse = true;
        }
        for (llvm::CallInst* ci : selfCalls) {
            std::vector<llvm::Value*> a;
            a.push_back(nf->getArg(0));
            for (llvm::Value* v : ci->args()) a.push_back(v);
            llvm::IRBuilder<> rb(ci);
            llvm::CallInst* nc = rb.CreateCall(nf, a);
            nc->setDebugLoc(ci->getDebugLoc());
            ci->replaceAllUsesWith(nc);
            ci->eraseFromParent();
        }
        if (badUse) {
            console.reportError(Console::SEMANTIC_ERROR,
                "Closure '" + name + "' cannot escape the function that creates it", FileSpan{});
        }
    }
    lambda->replaceAllUsesWith(llvm::UndefValue::get(lambda->getType()));
    lambda->eraseFromParent();
    nf->setName(oldName);
    // registerFunction put the OLD function into the scope under this name; it was just erased, so a later
    // use of the name as a value (let g = f; apply(f)) would read a dangling pointer. Point it at the new one.
    activeScope->set(oldName, nf);

    // 5. Inside the closure: each captured alloca is read from env
    {
        llvm::BasicBlock& entry = nf->getEntryBlock();
        llvm::IRBuilder<> eb(&entry, entry.begin());
        llvm::ArrayType* envTy = llvm::ArrayType::get(ptrTy, captures.size());
        for (size_t i = 0; i < captures.size(); ++i) {
            llvm::Value* slot = eb.CreateConstInBoundsGEP2_32(envTy, nf->getArg(0), 0, static_cast<unsigned>(i));
            llvm::Value* cap = eb.CreateLoad(ptrTy, slot, "cap." + std::to_string(i));
            captures[i]->replaceUsesWithIf(cap, [nf, cap](llvm::Use& u) {
                auto* user = llvm::dyn_cast<llvm::Instruction>(u.getUser());
                return user && user->getFunction() == nf && user != cap;
            });
        }
    }

    // 6. In the creator: build the env on its stack, holding the addresses of the captured variables
    llvm::ArrayType* envTy = llvm::ArrayType::get(ptrTy, captures.size());
    llvm::IRBuilder<> cb(&creator->getEntryBlock(), creator->getEntryBlock().begin());
    llvm::AllocaInst* env = cb.CreateAlloca(envTy, nullptr, name + ".env");
    for (size_t i = 0; i < captures.size(); ++i) {
        llvm::Value* slot = Builder->CreateConstInBoundsGEP2_32(envTy, env, 0, static_cast<unsigned>(i));
        Builder->CreateStore(captures[i], slot);
    }

    ClosureInfo info;
    info.env = env;
    info.creator = creator;
    info.name = name;
    closureInfo_[nf] = info;
}

llvm::StructType* IRGenerator::closureStructType() {
    llvm::StructType* t = llvm::StructType::getTypeByName(*Context, "omni.closure");
    if (!t) {
        llvm::Type* p = llvm::PointerType::get(*Context, 0);
        t = llvm::StructType::create(*Context, {p, p}, "omni.closure");
    }
    return t;
}

// (ptr env, params...) => fn(params...): lets a plain function be called through the closure calling convention.
llvm::Function* IRGenerator::getClosureThunk(llvm::Function* fn) {
    const std::string name = fn->getName().str() + ".cthunk";
    if (auto* existing = fn->getParent()->getFunction(name)) return existing;

    std::vector<llvm::Type*> params;
    params.push_back(llvm::PointerType::get(*Context, 0));
    for (llvm::Type* p : fn->getFunctionType()->params()) params.push_back(p);
    llvm::FunctionType* ft = llvm::FunctionType::get(fn->getReturnType(), params, false);
    llvm::Function* thunk = llvm::Function::Create(ft, llvm::Function::InternalLinkage, name, fn->getParent());
    thunk->getArg(0)->setName("env");

    llvm::IRBuilder<> tb(*Context);
    tb.SetInsertPoint(llvm::BasicBlock::Create(*Context, "entry", thunk));
    std::vector<llvm::Value*> fwd;
    for (unsigned i = 1; i < thunk->arg_size(); ++i) fwd.push_back(thunk->getArg(i));
    llvm::CallInst* call = tb.CreateCall(fn, fwd);
    if (fn->getReturnType()->isVoidTy()) tb.CreateRetVoid(); else tb.CreateRet(call);
    return thunk;
}

llvm::Value* IRGenerator::makeClosureValue(llvm::Function* fn) {
    if (fn->isVarArg()) {
        console.reportError(Console::SEMANTIC_ERROR,
            "A variadic function cannot be converted to a closure: '" + fn->getName().str() + "'", FileSpan{});
        return nullptr;
    }
    llvm::Value* code = nullptr;
    llvm::Value* env = nullptr;
    auto ci = closureInfo_.find(fn);
    if (ci != closureInfo_.end()) {          // capturing local function: its own code + the creator's env
        code = fn;
        env = ci->second.env;
    } else {                                  // plain fn: thunk that ignores env
        code = getClosureThunk(fn);
        env = llvm::ConstantPointerNull::get(llvm::PointerType::get(*Context, 0));
    }
    llvm::Value* v = llvm::UndefValue::get(closureStructType());
    v = Builder->CreateInsertValue(v, code, {0}, "closure.code");
    v = Builder->CreateInsertValue(v, env, {1}, "closure");
    return v;
}

// Called when the creator's body is complete. A capturing function may be called by name, or converted
// to a closure(T) => R call argument ({code, env} built right at the call). Anything else lets it escape.
void IRGenerator::checkClosureEscapes(llvm::Function* creator) {
    std::function<bool(llvm::Value*)> flowsOnlyToCallArgs = [&](llvm::Value* v) -> bool {
        for (llvm::Use& u : v->uses()) {
            llvm::User* user = u.getUser();
            if (auto* iv = llvm::dyn_cast<llvm::InsertValueInst>(user)) {
                if (!flowsOnlyToCallArgs(iv)) return false;
            } else if (llvm::isa<llvm::Constant>(user)) {
                // IRBuilder folds insertvalue(undef, fn, 0) into a ConstantStruct; follow it to its real users
                if (!flowsOnlyToCallArgs(user)) return false;
            } else if (auto* call = llvm::dyn_cast<llvm::CallInst>(user)) {
                if (call->getCalledOperand() == v) return false;   // a pair is never the callee
            } else if (auto* st = llvm::dyn_cast<llvm::StoreInst>(user)) {
                // stored into a closure-typed local (`let c: closure(T) => R = f;`): it stays in the creator's frame
                auto* dst = llvm::dyn_cast<llvm::AllocaInst>(st->getPointerOperand());
                if (st->getValueOperand() != v || !dst || dst->getAllocatedType() != closureStructType()) return false;
            } else {
                return false;                                       // returned, stored elsewhere, ...
            }
        }
        return true;
    };

    for (auto it = closureInfo_.begin(); it != closureInfo_.end(); ++it) {
        if (it->second.creator != creator) continue;
        llvm::Function* cl = it->first;
        for (llvm::Use& u : cl->uses()) {
            auto* ci = llvm::dyn_cast<llvm::CallInst>(u.getUser());
            if (ci && ci->getCalledOperand() == cl) continue;
            if (llvm::isa<llvm::InsertValueInst>(u.getUser()) || llvm::isa<llvm::Constant>(u.getUser())) {
                if (flowsOnlyToCallArgs(u.getUser())) continue;
            }
            console.reportError(Console::SEMANTIC_ERROR,
                "Closure '" + it->second.name + "' captures variables of '" + creator->getName().str() +
                "' and cannot escape it (returned, stored, or passed as a value)", it->second.span);
            break;
        }
    }
}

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

void IRGenerator::generateFunctionBody( 
    const std::string& name,
    llvm::Function* function,
    std::vector<std::shared_ptr<Expression>>& params,
    std::vector<std::shared_ptr<Expression>>& body,
    std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>> scope
) {
    DEBUG_LOG("Generating body for function: " + function->getName().str());
    DEBUG_LOG("Function return type: " + debugType(function->getReturnType()));

    auto savedIP = Builder->saveIP();  // Save current insertion point

    // Closures: remember which bodies are in progress (a nested function is generated at its creation point).
    struct BodyStackGuard {
        IRGenerator* g;
        BodyStackGuard(IRGenerator* gen, llvm::Function* fn) : g(gen) { g->bodyStack_.push_back(fn); }
        ~BodyStackGuard() { g->bodyStack_.pop_back(); }
    } bodyStackGuard{this, function};

    // Debug info (-g): this body's instructions belong to this function's DISubprogram. The location of the
    // function being generated when this one was requested comes back on every exit path.
    struct DebugLocRestore {
        llvm::IRBuilder<>* builder; llvm::DebugLoc saved; bool active;
        ~DebugLocRestore() { if (active) builder->SetCurrentDebugLocation(saved); }
    } debugLocRestore{Builder.get(), Builder->getCurrentDebugLocation(), debugInfo_ != nullptr};
    if (debugInfo_) {
        FileSpan firstSpan;
        for (const auto& bodyExpr : body) {
            if (bodyExpr && bodyExpr->getSpan().hasPosition()) { firstSpan = bodyExpr->getSpan(); break; }
        }
        Builder->SetCurrentDebugLocation(debugInfo_->enterFunction(function, firstSpan));
    }

    // Create entry block
    llvm::BasicBlock* entry = llvm::BasicBlock::Create(*Context, "entry", function);
    Builder->SetInsertPoint(entry);
    DEBUG_LOG("Created entry block for function: " + function->getName().str());

    // In JIT mode the user's main is renamed "__main" (IRGeneratorCodegen.cpp), so accept that name too, otherwise
    // the call to __top_level__ (file-level statements, non-constant global initialisers) is never inserted.
    if (name == "main" || name == "__main") {
        DEBUG_LOG("Inserting call to __top_level__ inside main");

        // Binary stdio on Windows (see addMainFunction): a user-defined main reaches here instead.
        if (configs.resolveTargetOS() == TargetOS::Windows && configs.mode != CompileMode::JIT) {
            llvm::Type* i32 = llvm::Type::getInt32Ty(*Context);
            llvm::FunctionCallee setMode = Module->getOrInsertFunction(
                "_setmode", llvm::FunctionType::get(i32, {i32, i32}, false));
            for (int fd = 0; fd <= 2; ++fd) {
                Builder->CreateCall(setMode, {Builder->getInt32(fd), Builder->getInt32(0x8000)});
            }
        }
    
        std::vector<llvm::Value*> topLevelArgs; // no arguments
        llvm::Value* topLevelCall = createCall("__top_level__", topLevelArgs, entry);
        
        if (!topLevelCall) {
            console.reportError(Console::SEMANTIC_ERROR, "Failed to insert call to __top_level__ in main", FileSpan{});
            Builder->CreateUnreachable();
            popScope();
            popActiveBlock();
            function->eraseFromParent();
            return;
        }
    
        DEBUG_LOG("Successfully inserted call to __top_level__ inside main");
    }    
    
    // Create a new scope for function parameters + body
    pushScope(name);
    DEBUG_LOG("Pushed new scope for function");

    // Destructor scope for the function body. The guard restores the outer function's state on every
    // exit path (this body may be compiled while another function's body is in progress).
    struct FnDtorGuard {
        IRGenerator* g; size_t depth; size_t base;
        ~FnDtorGuard() { g->dtorScopes_.resize(depth); g->dtorBase_ = base; }
    } fnDtorGuard{this, dtorScopes_.size(), dtorBase_};
    beginDtorScope();
    dtorBase_ = dtorScopes_.size() - 1;
    auto localScope = scope->createChildScope(name);

    // Find the count index as before
    int countIndex = -1;
    for (int i = 0; i < (int)params.size(); ++i) {
        auto param = std::dynamic_pointer_cast<FunctionInputExpression>(params[i]);
        if (!param) {
            console.reportError(Console::SEMANTIC_ERROR, "Expected a parameter for parameter " + std::to_string(i), FileSpan{});
            popScope();
            Builder->restoreIP(savedIP);
            return; // or return error
        }
        if (param->isVariadic) {
            countIndex = i - 1;
            break;
        }
    }

    // Create allocas for parameters in the entry block
    int index = 0;
    bool foundArgsCount = false;
    for (auto& arg : function->args()) {
        std::string argName = arg.getName().str();
        DEBUG_LOG("Allocating parameter: " + argName + " with type: " + debugType(arg.getType()));

        // Bounds-check before indexing: the variadic case allows index == params.size()
        std::shared_ptr<FunctionInputExpression> param = index < (int)params.size()
            ? std::dynamic_pointer_cast<FunctionInputExpression>(params[index])
            : nullptr;

        // if there is a variadic parameter there is one extra parameter
        if ((countIndex >= 0 ? index >= params.size() + 1 : index >= params.size())) {
            console.reportError(Console::SEMANTIC_ERROR, "Parameter index out of bounds: " + std::to_string(index), FileSpan{});
            break;
        }

        // Parameters are spilled into entry-block stack slots so they are assignable like any local
        // (`w = w + x;`). An LLVM argument is an SSA value with no storage, so storing into it fails
        // module verification ("Store operand must be a pointer"). Reads go through getVariable,
        // which loads from the slot, exactly as it does for `let` locals; `&param` now returns the
        // real slot. `this` stays a direct SSA argument: it is never reassigned and every method
        // reads it, so there is no reason to add a load on that hot path.
        if (argName == "this" || argName.empty()) {
            activeScope->set(argName, &arg);
            if (debugInfo_ && argName == "this" && arg.getType()->isPointerTy()) {
                // -g only: an SSA argument has no address, so mirror it into a stack slot just for the debugger.
                // The type spelling comes from the method's mangled name ("Str.String.set" -> "Str.String*").
                llvm::IRBuilder<> tmpBuilder(&function->getEntryBlock(), function->getEntryBlock().begin());
                llvm::AllocaInst* thisSlot = tmpBuilder.CreateAlloca(arg.getType(), nullptr, "this.addr");
                Builder->CreateStore(&arg, thisSlot);
                DebugTypeHint thisHint;
                const std::string fname = function->getName().str();
                if (const size_t dot = fname.rfind('.'); dot != std::string::npos && dot > 0) thisHint.name = fname.substr(0, dot) + "*";
                debugInfo_->declareParameter(*Builder, thisSlot, "this", static_cast<unsigned>(index) + 1, thisHint, FileSpan{});
            }
        } else {
            llvm::IRBuilder<> tmpBuilder(&function->getEntryBlock(), function->getEntryBlock().begin());
            llvm::AllocaInst* alloca = tmpBuilder.CreateAlloca(arg.getType(), nullptr, argName + ".addr");
            Builder->CreateStore(&arg, alloca);
            activeScope->set(argName, alloca);
            if (debugInfo_) {
                debugInfo_->declareParameter(*Builder, alloca, argName, static_cast<unsigned>(index) + 1,
                                             param ? makeDebugTypeHint(param->getType()) : DebugTypeHint{},
                                             param ? param->getSpan() : FileSpan{});
            }

            // A u8/u16/u32/u64 parameter must zero-extend when widened (S10, W02): mark its slot so
            // getVariable flags every load from it as unsigned.
            if (param && param->getType()) {
                void markUnsignedStorage(const llvm::Value*);
                switch (param->getType()->getKind()) {
                    case Kind::UInt8: case Kind::UInt16: case Kind::UInt32: case Kind::UInt64:
                    case Kind::Size_t:
                        markUnsignedStorage(alloca);
                        break;
                    default: break;
                }
            }

            // A by-value struct parameter owns its copy (createCall copied it through the copy constructor, or
            // moved a temporary in), so the callee destroys it. Only structs that have both a destructor and a
            // copy constructor: for the others the caller still owns the one real object.
            if (auto* st = llvm::dyn_cast<llvm::StructType>(arg.getType()); st && st->hasName() &&
                findDestructor(st->getName().str()) && findCopyConstructor(st->getName().str())) {
                registerDtorLocal(alloca, st);
            }
        }

        // Function-pointer parameters: register the callee's LLVM FunctionType under
        // "*<paramName>". With opaque pointers the arg's llvm type is just `ptr`, so
        // createCall needs this entry to build the indirect call.
        if (param && param->getType()) {
            std::shared_ptr<Type> fnType = param->getType();
            if (fnType->isPointer() && fnType->getPointeeType() && fnType->getPointeeType()->isFunction()) {
                fnType = fnType->getPointeeType();
            }
            if (fnType->isFunction()) {
                auto fn = std::dynamic_pointer_cast<FunctionType>(fnType);
                llvm::Type* retTy = fn ? resolveLLVMType(fn->returnType) : nullptr;
                std::vector<llvm::Type*> pty;
                bool ok = (retTy != nullptr);
                if (fn) {
                    for (const auto& p : fn->parameterTypes) {
                        llvm::Type* t = resolveLLVMType(p);
                        if (!t) { ok = false; break; }
                        pty.push_back(t);
                    }
                }
                if (ok) {
                    activeScope->addType("*" + argName, llvm::FunctionType::get(retTy, pty, fn->isVarArg));
                    DEBUG_LOG("Registered function type for parameter '*" + argName + "'");
                } else {
                    DEBUG_LOG("Could not resolve function type for parameter '" + argName + "'");
                }
            }
        }

        DEBUG_LOG("Stored parameter '" + argName + "' in scope.");

        index++;
    }

    if (function->getFunctionType()->isVarArg()) {
        // 1. Allocate va_list variable (usually a pointer-sized alloca)
        // llvm::Type* i8Ty = llvm::Type::getInt8Ty(*Context);
        // llvm::Type* i8PtrTy = llvm::PointerType::getUnqual(i8Ty);
        // llvm::AllocaInst* vaListAlloca = createEntryBlockAlloca(function, i8PtrTy, "va_list");
        
        // 2. Insert call to llvm.va_start intrinsic with the va_list
        // llvm::FunctionCallee vaStartCallee = llvm::Intrinsic::getOrInsertDeclaration(Module.get(), llvm::Intrinsic::vastart);
        // llvm::Function* vaStartFunc = llvm::dyn_cast<llvm::Function>(vaStartCallee.getCallee());

        // Builder->CreateCall(vaStartFunc, { vaListAlloca });

        // Now, you can expose vaListAlloca in the scope so the function's body codegen
        // can generate llvm.va_arg calls as needed to fetch variadic arguments dynamically.

        // activeScope->set("va_list", vaListAlloca);

        // Note: You should also insert llvm.va_end before the function returns,
        // ideally right before every return instruction. You can either:
        // - Track all return points and insert va_end calls there, or
        // - Insert one before the function epilogue if you have a single return.
    }


    // A `<Struct>.destructor` also destroys the struct's members once its own body has run: first in
    // reverse declaration order, after every local of the body. Entries run in reverse registration order,
    // so registering the members now (before any body local) makes them run last. Registering them in the
    // function-level scope also covers every `return` inside the destructor. emitDtors skips member types
    // that have no destructor of their own.
    {
        const std::string fname = function->getName().str();
        const size_t dpos = fname.find(".destructor");
        const bool isDtor = dpos != std::string::npos
            && (fname.size() == dpos + 11 || !std::isalnum(static_cast<unsigned char>(fname[dpos + 11])))
            && function->arg_size() == 1 && function->getArg(0)->getName() == "this";
        if (isDtor) {
            if (auto* owner = llvm::StructType::getTypeByName(*Context, fname.substr(0, dpos))) {
                for (unsigned i = 0; i < owner->getNumElements(); ++i) {
                    auto* memberType = llvm::dyn_cast<llvm::StructType>(owner->getElementType(i));
                    if (!memberType || !memberType->hasName()) continue;
                    llvm::Value* memberPtr = Builder->CreateStructGEP(owner, function->getArg(0), i, "member.dtor");
                    registerDtorLocal(memberPtr, memberType);
                }
            }
        }
    }

    // Step 6c: a constructor of a polymorphic class stores its vtable pointer into the hidden __vptr field, AFTER the
    // base constructor ran (so the most derived constructor wins). With an explicit `: A(x)` parent call (the first
    // body statement) the store happens right after that statement.
    bool vptrAfterFirstStmt = false;
    bool vptrExplicitParent = false;
    std::string vptrOwner;
    auto emitVptrStore = [&](const std::string& cls) {
        auto sit = classVTableSlots().find(cls);
        auto pit = classVptrPaths().find(cls);
        if (sit == classVTableSlots().end() || pit == classVptrPaths().end() || sit->second.empty()) return;
        auto* st = llvm::StructType::getTypeByName(*Context, cls);
        if (!st) return;
        llvm::GlobalVariable* gv = getOrCreateVTableGlobal(function->getParent(), cls);
        if (!gv) return;
        std::vector<llvm::Value*> idx{ Builder->getInt32(0) };
        for (unsigned i : pit->second) idx.push_back(Builder->getInt32(i));
        llvm::Value* slot = Builder->CreateInBoundsGEP(st, function->getArg(0), idx, "vptr.slot");
        Builder->CreateStore(gv, slot);
    };

    // A `<T>.constructor` stores the declared field defaults first, so fields the constructor does not
    // assign keep them (K02: `struct S { n: int = 7; constructor(v: int) {...} }`).
    // Step 4: a constructor of a class with a base then initialises the embedded base subobject (element 0):
    // the base's own field defaults, then `Base.constructor(this)` (which does the same for ITS base), and only
    // after that the derived body runs. An explicit parent call with arguments is not supported yet.
    {
        std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>>& typeFieldDefaultExprs();
        std::unordered_map<std::string, std::string>& classBaseNames();
        const std::string fname = function->getName().str();
        const size_t cpos = fname.find(".constructor");
        if (cpos != std::string::npos && function->arg_size() >= 1 && function->getArg(0)->getName() == "this") {
            const std::string ownerName = fname.substr(0, cpos);
            auto* owner = llvm::StructType::getTypeByName(*Context, ownerName);
            llvm::Value* thisArg = function->getArg(0);

            // Stores the declared defaults of the fields `t` itself declares (not the embedded base's element 0).
            auto storeDefaults = [&](const std::string& key, llvm::StructType* t, llvm::Value* ptr) {
                auto it = typeFieldDefaultExprs().find(key);
                if (it == typeFieldDefaultExprs().end() || it->second.size() != t->getNumElements()) return;
                const unsigned first = classBaseNames().count(key) ? 1u : 0u;
                for (unsigned i = first; i < t->getNumElements(); ++i) {
                    if (!it->second[i]) continue;
                    llvm::Value* v = codegen(it->second[i], localScope);
                    if (!v) continue;
                    llvm::Type* expected = t->getElementType(i);
                    if (v->getType()->isPointerTy() && !expected->isPointerTy()) v = Builder->CreateLoad(expected, v);
                    if (v->getType() != expected) v = generateCast(v, expected);
                    if (!v || v->getType() != expected) continue;   // incompatible default: leave the field as is
                    Builder->CreateStore(v, Builder->CreateStructGEP(t, ptr, i));
                }
            };

            if (owner) {
                // Only constructors with user parameters: a `this`-only constructor is called after createStructInstance
                // / createNew already stored the defaults (or a field literal's values), which this would overwrite.
                if (function->arg_size() >= 2) storeDefaults(ownerName, owner, thisArg);

                if (classBaseNames().count(ownerName) && owner->getNumElements() > 0) {
                    auto* baseSt = llvm::dyn_cast<llvm::StructType>(owner->getElementType(0));
                    if (baseSt && baseSt->hasName()) {
                        const std::string baseName = baseSt->getName().str();
                        llvm::Value* basePtr = Builder->CreateStructGEP(owner, thisArg, 0, "base.this");
                        storeDefaults(baseName, baseSt, basePtr);
                        // `constructor(x: int) : A(x) { ... }` is parsed into a first body statement
                        // `this.__base.constructor(x);`. Then that call IS the base initialisation: the implicit
                        // parameterless Base.constructor below must not run as well (double init, or a bogus
                        // "no constructor without parameters" error when the base only has parameterised ones).
                        bool explicitParentInit = false;
                        if (!body.empty() && body.front()) {
                            const std::string first = body.front()->toString();
                            explicitParentInit = first.rfind("Call: " + baseName + ".constructor", 0) == 0;
                        }

                        vptrExplicitParent = explicitParentInit;
                        llvm::Function* baseCtor = nullptr;
                        if (!explicitParentInit) {
                            for (llvm::Function& f : function->getParent()->functions()) {
                                if (f.getName().starts_with(baseName + ".constructor") && f.arg_size() == 1) { baseCtor = &f; break; }
                            }
                        }
                        if (explicitParentInit) {
                            // the explicit call in the body does the work
                        } else if (baseCtor) {
                            Builder->CreateCall(baseCtor, { basePtr });
                        } else {
                            console.reportError(
                                Console::SEMANTIC_ERROR,
                                "Class '" + ownerName + "' derives from '" + baseName + "', which has no constructor without parameters",
                                "To resolve this:\n"
                                "1. Give '" + baseName + "' a constructor that takes no parameters\n"
                                "2. Or call a base constructor explicitly: `constructor(...) : " + baseName + "(args) { }`",
                                FileSpan{}
                            );
                        }
                    }
                }

                // Step 6c: vtable pointer (after the base is initialised).
                vptrOwner = ownerName;
                if (vptrExplicitParent) vptrAfterFirstStmt = true;
                else emitVptrStore(ownerName);
            }
        }
    }

    // Generate function body
    llvm::Value* retVal = nullptr;

    for (const auto& expr : body) {
        if (currentBlockHasTerminator()) {
            break; // Don't emit instructions after return
        }

        if (auto varAssign = std::dynamic_pointer_cast<VariableAssignment>(expr)) {
            if (!varAssign->isStatic) {
                varAssign->isGlobal = false;
            }
        }

        if (expr) {
            DEBUG_LOG("Generating code for expression: " + expr->toString());
            retVal = codegen(expr, localScope);
        }

        if (vptrAfterFirstStmt) {   // step 6c: the explicit parent-constructor call was the first statement
            vptrAfterFirstStmt = false;
            if (!currentBlockHasTerminator()) emitVptrStore(vptrOwner);
        }

        if (retVal) {
            DEBUG_LOG("Body expression result type: " + debugType(retVal->getType()));
        } 
    }

    // Handle implicit return if needed
    if (!currentBlockHasTerminator()) {
        emitDtors(dtorBase_);   // fall off the end of the function: destroy its locals
        if (function->getReturnType()->isVoidTy()) {
            DEBUG_LOG("Creating void return for function: " + function->getName().str());
            Builder->CreateRetVoid();
        } 
        // CHANGE: Handle __top_level__ explicit default return
        else if (function->getName() == "__top_level__") {
            DEBUG_LOG("Creating default i32 return 0 for __top_level__");
            Builder->CreateRet(Builder->getInt32(0));
        }
        else if (retVal) {
            DEBUG_LOG("Creating return with value type: " + debugType(retVal->getType()));
            DEBUG_LOG("Function expects return type: " + debugType(function->getReturnType()));

            // Ensure return value matches function type
            if (retVal->getType() != function->getReturnType()) {
                DEBUG_LOG("Return type mismatch: attempting cast");
                llvm::Value* castedRet = generateCast(retVal, function->getReturnType());
                if (!castedRet) {
                    console.reportError(Console::TYPE_ERROR, "Failed to cast return value in function: " + function->getName().str(), FileSpan{});
                    Builder->CreateUnreachable();
                    popScope();
                    Builder->restoreIP(savedIP);
                    return;
                }
                retVal = castedRet;
                DEBUG_LOG("Cast successful. New return type: " + debugType(retVal->getType()));
            }
            Builder->CreateRet(retVal);
            DEBUG_LOG("Created return instruction for function: " + function->getName().str());
        } else {
            // Error: Non-void function missing return
            console.reportWarning("Non-void function missing return: " + function->getName().str(), FileSpan{});
            // Keep the block well-formed so the verifier / later terminator checks don't trip
            Builder->CreateUnreachable();
        }
    }

    popScope();  // Parameters + function body scope
    DEBUG_LOG("Popped function scope");

    checkClosureEscapes(function);
    {
        FileSpan safeSpan;
        bool found = false, allSafe = true;
        for (const auto& e : body) {
            if (!e || !e->getSpan().hasPosition()) continue;
            if (!SafeRegions::contains(e->getSpan())) { allSafe = false; break; }
            if (!found) { safeSpan = e->getSpan(); found = true; }
        }
        if (found && allSafe) checkLocalEscapes(function, safeSpan);
    }   // closures created in this body must only be called, not used as values

    Builder->restoreIP(savedIP); 

    // A user-defined main (JIT: "__main"): a throw that nothing caught leaves __omni_err_flag set when it returns.
    // addMainFunction only covers the generated main, so wrap the user's: the real body is renamed and a function
    // with the original name calls it, then reports the uncaught exception on stderr and exits non-zero.
    if ((name == "main" || name == "__main") && !function->empty() && !function->isDeclaration()) {
        llvm::FunctionType* fnType = function->getFunctionType();
        const std::string originalName = function->getName().str();
        const llvm::GlobalValue::LinkageTypes originalLinkage = function->getLinkage();
        function->setName("__user_" + originalName);
        function->setLinkage(llvm::Function::InternalLinkage);

        // A void main gets an i32 wrapper (returns 0), so the host can always use the result as the exit code.
        llvm::FunctionType* wrapperType = fnType->getReturnType()->isVoidTy()
            ? llvm::FunctionType::get(llvm::Type::getInt32Ty(*Context), fnType->params(), false)
            : fnType;
        llvm::Function* wrapper = llvm::Function::Create(wrapperType, originalLinkage, originalName, Module.get());
        llvm::IRBuilder<> wb(*Context);   // separate builder: the generator's own insertion state stays untouched
        llvm::BasicBlock* wEntry = llvm::BasicBlock::Create(*Context, "entry", wrapper);
        wb.SetInsertPoint(wEntry);

        std::vector<llvm::Value*> forwarded;
        for (auto& a : wrapper->args()) forwarded.push_back(&a);
        llvm::Value* userResult = wb.CreateCall(function, forwarded);

        llvm::Type* i32 = llvm::Type::getInt32Ty(*Context);
        llvm::GlobalVariable* flag = errorGlobal("__omni_err_flag", wb.getInt8Ty());
        llvm::Value* raised = wb.CreateICmpNE(wb.CreateLoad(wb.getInt8Ty(), flag), wb.getInt8(0));
        llvm::BasicBlock* uncaught = llvm::BasicBlock::Create(*Context, "uncaught", wrapper);
        llvm::BasicBlock* clean = llvm::BasicBlock::Create(*Context, "clean", wrapper);
        wb.CreateCondBr(raised, uncaught, clean);

        wb.SetInsertPoint(uncaught);
        const std::string msg = "error: uncaught exception (a throw had no matching catch)\n";
        llvm::Value* text = wb.CreateGlobalString(msg, "uncaught.msg");
        llvm::FunctionCallee writeFn = Module->getOrInsertFunction(
            configs.resolveTargetOS() == TargetOS::Windows ? "_write" : "write",
            llvm::FunctionType::get(i32, {i32, llvm::PointerType::getUnqual(*Context), i32}, false));
        wb.CreateCall(writeFn, {wb.getInt32(2), text, wb.getInt32(static_cast<uint32_t>(msg.size()))});
        if (wrapperType->getReturnType()->isIntegerTy(32)) {
            wb.CreateRet(wb.getInt32(1));
        } else {
            // Other return types have no exit code to return: leave through exit(1) so the status is still non-zero.
            llvm::FunctionCallee exitFn = Module->getOrInsertFunction(
                "exit", llvm::FunctionType::get(llvm::Type::getVoidTy(*Context), {i32}, false));
            wb.CreateCall(exitFn, {wb.getInt32(1)});
            wb.CreateUnreachable();
        }

        wb.SetInsertPoint(clean);
        wb.CreateCall(getGlobalDtorsFunction(Module.get(), *Context));   // body added later by fillGlobalDtors
        if (fnType->getReturnType()->isVoidTy()) wb.CreateRet(wb.getInt32(0));
        else wb.CreateRet(userResult);
    }
}

} // namespace Omniscript