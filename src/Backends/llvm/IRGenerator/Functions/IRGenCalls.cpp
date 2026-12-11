#include "IRGenFunctionsInternal.h"

namespace Omniscript {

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
            args.insert(args.begin(), closureEnvValue(ci->second));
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

}