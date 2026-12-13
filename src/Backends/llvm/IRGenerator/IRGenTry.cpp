// src/Backends/llvm/IRGenerator/IRGenTry.cpp
// try / catch / throw: see the "try / throw" section of IRGenerator.h for the model.
#include <omniscript/Backends/LLVM/IRGenerator.h>
#include <omniscript/Expressions/BlockExpression.h>
#include <omniscript/Expressions/TryExpression.h>
#include <cstdint>

namespace Omniscript {

// Class name -> name of its base class (IRGeneratorObjects.cpp). Used to let `catch (e: Base)` match a thrown Derived.
std::unordered_map<std::string, std::string>& classBaseNames();

namespace {

constexpr uint64_t kErrorBufferSize = 64;   // inline payload buffer; larger values are a compile error for now

// A catch clause matches on the type name the throw side and the catch side both get from Type::getName().
// Comparing a 64-bit FNV-1a hash of that name keeps the runtime check a single integer compare and works across
// modules (no string pointers to unify). A collision between two different type names is theoretically possible.
uint64_t errorTypeId(const std::string& name) {
    uint64_t h = 14695981039346656037ULL;
    for (unsigned char c : name) { h ^= c; h *= 1099511628211ULL; }
    return h;
}

// A thrown class also records the type ids of its ancestors (nearest first, zero padded), so a catch clause for a
// base class matches. Deeper hierarchies than this are cut off.
constexpr unsigned kErrorChainDepth = 8;

std::vector<uint64_t> errorAncestorIds(const std::string& name) {
    std::vector<uint64_t> ids;
    auto& bases = classBaseNames();
    std::string cur = name;
    for (unsigned i = 0; i < kErrorChainDepth; ++i) {
        auto it = bases.find(cur);
        if (it == bases.end() || it->second.empty()) break;
        ids.push_back(errorTypeId(it->second));
        cur = it->second;
    }
    return ids;
}

// True when some class derives (directly) from `name`: only then can a thrown value reach a clause for it by ancestry.
bool isBaseOfAnyClass(const std::string& name) {
    for (const auto& kv : classBaseNames()) if (kv.second == name) return true;
    return false;
}

struct TryTargetGuard {
    std::vector<IRGenerator::TryTarget>& stack;
    bool active = true;
    explicit TryTargetGuard(std::vector<IRGenerator::TryTarget>& s) : stack(s) {}
    void pop() { if (active) { stack.pop_back(); active = false; } }
    ~TryTargetGuard() { pop(); }
};

} // namespace

bool IRGenerator::errorStateIsThreadLocal() const {
    if (configs.isJITMode()) return false;                    // Hybrid counts as JIT: the same module may be JIT-run
    if (configs.uefi) return false;                           // freestanding: no TLS runtime
    if (configs.targetOS == TargetOS::WebAssembly) return false;
    return true;
}

// The module-level cells: __omni_err_flag (i8), __omni_err_type (i64 type id), __omni_err_buf ([64 x i8]) and
// __omni_err_chain ([8 x i64] ancestor ids).
// linkonce_odr + comdat so every module can define them and the linker keeps one copy.
llvm::GlobalVariable* IRGenerator::errorGlobal(const char* name, llvm::Type* type) {
    llvm::Module* mod = currentModule ? &*currentModule : &*Module;
    if (auto* existing = mod->getGlobalVariable(name)) return existing;
    auto* g = new llvm::GlobalVariable(*mod, type, /*isConstant=*/false, llvm::GlobalValue::LinkOnceODRLinkage,
                                       llvm::Constant::getNullValue(type), name);
    g->setComdat(mod->getOrInsertComdat(name));
    if (type->isArrayTy()) g->setAlignment(llvm::Align(16));
    // Each thread needs its own error state, otherwise two threads throwing at once overwrite each other's flag
    // and payload. Thread-local storage is only emitted where it is known to work: native AOT builds. The ORC
    // JIT (no TLS platform set up in LLJITBuilder), freestanding UEFI (no TLS runtime) and wasm (no atomics/TLS
    // by default) keep plain globals, so `try` stays single-threaded there.
    if (errorStateIsThreadLocal()) {
        g->setThreadLocal(true);
        // ARM64 Bionic refuses to start an executable whose TLS segment is aligned to less than 64 bytes.
        if (configs.targetOS == TargetOS::Android) g->setAlignment(llvm::Align(64));
    }
    return g;
}

// The error flag is set (or, for a throw, about to be set after cleanups). Run the cleanups of every scope between
// here and the handler, then jump to the innermost try of this function, or return from the function leaving the
// flag set for the caller's check. The flag is cleared while cleanups run so a destructor or defer that calls
// functions does not mistake the in-flight error for its own.
void IRGenerator::emitErrorExit(llvm::Value* skip) {
    if (!Builder->GetInsertBlock() || currentBlockHasTerminator()) return;
    llvm::Function* function = Builder->GetInsertBlock()->getParent();
    llvm::GlobalVariable* flag = errorGlobal("__omni_err_flag", Builder->getInt8Ty());

    const bool toHandler = !tryTargets_.empty() && tryTargets_.back().function == function;
    const size_t depth = toHandler ? tryTargets_.back().dtorDepth : dtorBase_;

    Builder->CreateStore(Builder->getInt8(0), flag);
    {
        const bool savedSuppress = suppressErrorChecks_;
        suppressErrorChecks_ = true;
        emitDtors(depth, skip);
        suppressErrorChecks_ = savedSuppress;
    }
    if (currentBlockHasTerminator()) return;
    Builder->CreateStore(Builder->getInt8(1), flag);

    if (toHandler) {
        Builder->CreateBr(tryTargets_.back().dispatch);
        return;
    }

    if (activeScope->get("va_list")) {   // same as createReturn
        llvm::Function* vaEnd = llvm::Intrinsic::getOrInsertDeclaration(Module.get(), llvm::Intrinsic::vaend);
        Builder->CreateCall(vaEnd, { activeScope->get("va_list") });
    }
    llvm::Type* retTy = function->getReturnType();
    if (retTy->isVoidTy()) Builder->CreateRetVoid();
    else Builder->CreateRet(llvm::Constant::getNullValue(retTy));   // value is meaningless: the caller checks the flag
}

// After a call: if the callee threw, propagate (cleanups, then the enclosing handler or return).
void IRGenerator::emitErrorCheckAfterCall(llvm::CallInst* call) {
    if (!call || suppressErrorChecks_ || !Builder->GetInsertBlock() || currentBlockHasTerminator()) return;
    if (auto* callee = call->getCalledFunction(); callee && callee->isIntrinsic()) return;

    llvm::Function* function = Builder->GetInsertBlock()->getParent();
    llvm::LLVMContext& ctx = Builder->getContext();
    llvm::GlobalVariable* flag = errorGlobal("__omni_err_flag", Builder->getInt8Ty());

    llvm::Value* raised = Builder->CreateICmpNE(Builder->CreateLoad(Builder->getInt8Ty(), flag, "err.flag"),
                                                Builder->getInt8(0), "err.raised");
    llvm::BasicBlock* propagate = llvm::BasicBlock::Create(ctx, "err.propagate", function);
    llvm::BasicBlock* cont = llvm::BasicBlock::Create(ctx, "err.cont");
    Builder->CreateCondBr(raised, propagate, cont);

    Builder->SetInsertPoint(propagate);
    emitErrorExit();
    cont->insertInto(function);
    Builder->SetInsertPoint(cont);
}

llvm::Value* IRGenerator::createThrow(const std::shared_ptr<ThrowExpression>& throwExpr, SymbolTableType scope) {
    if (!Builder->GetInsertBlock() || currentBlockHasTerminator()) return nullptr;
    llvm::Function* function = Builder->GetInsertBlock()->getParent();

    llvm::Value* val = codegen(throwExpr->value, scope);
    if (!val) {
        console.reportError(Console::RUNTIME_ERROR, "Failed to generate the value of throw", throwExpr->getSpan());
        return nullptr;
    }

    llvm::Type* ty = resolveLLVMType(throwExpr->value->getType());
    llvm::Module* mod = currentModule ? &*currentModule : &*Module;
    const uint64_t size = ty ? mod->getDataLayout().getTypeAllocSize(ty).getFixedValue() : 0;
    if (!ty || size == 0) {
        console.reportError(Console::TYPE_ERROR, "Cannot throw a value of type '" + throwExpr->typeName + "'",
                            "To resolve this:\n1. Throw a value with a size, such as a number, string or struct",
                            throwExpr->getSpan());
        return nullptr;
    }
    if (size > kErrorBufferSize) {
        console.reportError(Console::TYPE_ERROR,
                            "Cannot throw '" + throwExpr->typeName + "': it is " + std::to_string(size) +
                            " bytes and the inline error buffer holds " + std::to_string(kErrorBufferSize),
                            "To resolve this:\n1. Throw a smaller value\n2. Throw a pointer to the data instead",
                            throwExpr->getSpan());
        return nullptr;
    }

    llvm::GlobalVariable* buf = errorGlobal("__omni_err_buf", llvm::ArrayType::get(Builder->getInt8Ty(), kErrorBufferSize));
    llvm::GlobalVariable* typeId = errorGlobal("__omni_err_type", Builder->getInt64Ty());

    // Aggregates evaluate to their address (see ReturnExpression codegen): copy the bytes. Scalars are stored.
    if (val->getType()->isPointerTy() && (ty->isStructTy() || ty->isArrayTy())) {
        Builder->CreateMemCpy(buf, llvm::MaybeAlign(16), val, llvm::MaybeAlign(1), size);
    } else {
        if (val->getType() != ty) {
            llvm::Value* casted = generateCast(val, ty);
            if (!casted) {
                console.reportError(Console::TYPE_ERROR, "Cannot convert the thrown value to '" + throwExpr->typeName + "'",
                                    throwExpr->getSpan());
                return nullptr;
            }
            val = casted;
        }
        Builder->CreateStore(val, buf);
    }
    Builder->CreateStore(Builder->getInt64(errorTypeId(throwExpr->typeName)), typeId);
    {
        // Always rewritten, so the chain of an earlier throw can never match this one.
        llvm::ArrayType* chainTy = llvm::ArrayType::get(Builder->getInt64Ty(), kErrorChainDepth);
        llvm::GlobalVariable* chain = errorGlobal("__omni_err_chain", chainTy);
        const std::vector<uint64_t> ids = errorAncestorIds(throwExpr->typeName);
        std::vector<llvm::Constant*> elems;
        for (unsigned i = 0; i < kErrorChainDepth; ++i)
            elems.push_back(Builder->getInt64(i < ids.size() ? ids[i] : 0));
        Builder->CreateStore(llvm::ConstantArray::get(chainTy, elems), chain);
    }

    // A thrown local is moved into the buffer: its destructor must not run on the way out (same rule as return).
    llvm::Value* moved = nullptr;
    if (auto* ld = llvm::dyn_cast_or_null<llvm::LoadInst>(val)) moved = ld->getPointerOperand()->stripPointerCasts();
    else if (llvm::isa_and_nonnull<llvm::AllocaInst>(val)) moved = val;

    emitErrorExit(moved);

    // Anything emitted after the throw needs a valid insertion point; this block has no predecessors.
    llvm::BasicBlock* dead = llvm::BasicBlock::Create(Builder->getContext(), "throw.dead", function);
    Builder->SetInsertPoint(dead);
    return nullptr;
}

llvm::Value* IRGenerator::createTry(const std::shared_ptr<TryExpression>& tryExpr, SymbolTableType scope) {
    if (!Builder->GetInsertBlock() || currentBlockHasTerminator()) return nullptr;
    llvm::Function* function = Builder->GetInsertBlock()->getParent();
    llvm::LLVMContext& ctx = Builder->getContext();

    llvm::BasicBlock* dispatch = llvm::BasicBlock::Create(ctx, "try.dispatch", function);
    // Detached until the end, like createIfStatement's merge block, so it is the last block of the try in layout.
    llvm::BasicBlock* end = llvm::BasicBlock::Create(ctx, "try.end");

    llvm::GlobalVariable* flag = errorGlobal("__omni_err_flag", Builder->getInt8Ty());
    llvm::GlobalVariable* typeId = errorGlobal("__omni_err_type", Builder->getInt64Ty());
    llvm::GlobalVariable* buf = errorGlobal("__omni_err_buf", llvm::ArrayType::get(Builder->getInt8Ty(), kErrorBufferSize));
    llvm::ArrayType* chainTy = llvm::ArrayType::get(Builder->getInt64Ty(), kErrorChainDepth);
    llvm::GlobalVariable* chain = errorGlobal("__omni_err_chain", chainTy);
    llvm::Module* mod = currentModule ? &*currentModule : &*Module;

    // ---- the try body: a throw inside it (or in a callee, via the call check) lands in `dispatch` ----
    {
        TryTargetGuard guard(tryTargets_);
        tryTargets_.push_back({function, dispatch, dtorScopes_.size()});

        pushScope();
        struct ScopeGuard { IRGenerator* gen; ~ScopeGuard() { gen->popScope(); } } scopeGuard{this};
        beginDtorScope();
        codegen(tryExpr->body, scope);
        endDtorScope();
        guard.pop();   // clauses run outside this try: a throw in a catch block goes to the next one out
    }
    if (!currentBlockHasTerminator()) Builder->CreateBr(end);

    // ---- dispatch: first clause whose type matches wins; no match propagates outward ----
    Builder->SetInsertPoint(dispatch);
    llvm::Value* thrownType = Builder->CreateLoad(Builder->getInt64Ty(), typeId, "err.type");

    bool sawCatchAll = false;
    for (const auto& clause : tryExpr->clauses) {
        const bool typed = !clause.isCatchAll;
        llvm::BasicBlock* next = nullptr;

        if (typed) {
            llvm::BasicBlock* match = llvm::BasicBlock::Create(ctx, "catch.match", function);
            next = llvm::BasicBlock::Create(ctx, "catch.next", function);
            llvm::Value* wanted = Builder->getInt64(errorTypeId(clause.typeName));
            llvm::Value* hit = Builder->CreateICmpEQ(thrownType, wanted, "catch.hit");
            if (isBaseOfAnyClass(clause.typeName)) {   // `catch (e: Base)` also takes a thrown Derived
                for (unsigned i = 0; i < kErrorChainDepth; ++i) {
                    llvm::Value* slot = Builder->CreateConstInBoundsGEP2_32(chainTy, chain, 0, i);
                    llvm::Value* anc = Builder->CreateLoad(Builder->getInt64Ty(), slot, "err.anc");
                    hit = Builder->CreateOr(hit, Builder->CreateICmpEQ(anc, wanted), "catch.hit.anc");
                }
            }
            Builder->CreateCondBr(hit, match, next);
            Builder->SetInsertPoint(match);
        }

        Builder->CreateStore(Builder->getInt8(0), flag);   // handled: the error is no longer in flight

        pushScope();
        struct ScopeGuard { IRGenerator* gen; ~ScopeGuard() { gen->popScope(); } } scopeGuard{this};
        beginDtorScope();

        if (typed && clause.decl) {
            llvm::Value* declValue = codegen(clause.decl, scope);   // `let e: T;`
            llvm::Value* var = declValue ? declValue->stripPointerCasts() : nullptr;
            if (!llvm::isa_and_nonnull<llvm::AllocaInst>(var) && !llvm::isa_and_nonnull<llvm::GlobalVariable>(var))
                var = activeScope->get(clause.varName);   // the declaration did not hand back its storage
            llvm::Type* varTy = resolveLLVMType(clause.decl->type);
            if (!var || !varTy) {
                console.reportError(Console::INTERNAL_ERROR,
                                    "Could not find the storage of catch variable '" + clause.varName + "'",
                                    clause.decl->getSpan());
                endDtorScope();
                return nullptr;
            }
            const uint64_t size = mod->getDataLayout().getTypeAllocSize(varTy).getFixedValue();
            if (size > kErrorBufferSize) {
                console.reportError(Console::TYPE_ERROR,
                                    "Catch variable '" + clause.varName + "' has type '" + clause.typeName + "' which is " +
                                    std::to_string(size) + " bytes; the inline error buffer holds " +
                                    std::to_string(kErrorBufferSize),
                                    clause.decl->getSpan());
                endDtorScope();
                return nullptr;
            }
            Builder->CreateMemCpy(var, llvm::MaybeAlign(1), buf, llvm::MaybeAlign(16), size);
        }

        codegen(clause.body, scope);
        endDtorScope();
        if (!currentBlockHasTerminator()) Builder->CreateBr(end);

        if (typed) {
            Builder->SetInsertPoint(next);
        } else {
            sawCatchAll = true;
            break;   // the front end rejects clauses after a catch-all
        }
    }

    if (!sawCatchAll) {
        // Nothing matched: the error is still in flight. `tryTargets_` no longer holds this try, so this goes to
        // the enclosing try in this function, or returns with the flag set for the caller.
        emitErrorExit();
    }

    end->insertInto(function);
    Builder->SetInsertPoint(end);
    return nullptr;
}

} // namespace Omniscript