#include "IRGenFunctionsInternal.h"

namespace Omniscript {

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
    // Android: the program runs on its own thread and the activity keeps living after main returns (window,
    // canvas and input state are globals that the UI thread still uses), so the destructors are not called.
    // They are still filled in so the function stays well-formed; the optimiser drops the unused function.
    if (configs.resolveTargetOS() != TargetOS::Android)
        Builder->CreateCall(getGlobalDtorsFunction(Module.get(), *Context));
    else
        getGlobalDtorsFunction(Module.get(), *Context);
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

}
