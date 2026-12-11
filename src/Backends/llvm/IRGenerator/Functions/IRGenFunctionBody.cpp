#include "IRGenFunctionsInternal.h"

namespace Omniscript {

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

}
