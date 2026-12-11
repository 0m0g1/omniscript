#include "IRGenFunctionsInternal.h"

namespace Omniscript {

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

}
