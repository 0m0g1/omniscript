#include "IRGenFunctionsInternal.h"

namespace Omniscript {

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

llvm::GlobalVariable* getOrCreateInterfaceTable(llvm::Module* mod, const std::string& type, const std::string& iface) {
    if (!mod) return nullptr;
    llvm::GlobalVariable*& gv = interfaceTableGlobals()[{ mod, type + "|" + iface }];
    if (!gv) {
        auto* arrTy = llvm::ArrayType::get(llvm::PointerType::getUnqual(mod->getContext()), interfaceMethodCount(iface));
        gv = new llvm::GlobalVariable(*mod, arrTy, true, llvm::GlobalValue::ExternalLinkage, nullptr, "itable." + type + "." + iface);
    }
    return gv;
}

// Top-level objects, in declaration order (filled by assignVariable); destroyed in reverse when the program ends.
std::vector<llvm::GlobalVariable*>& globalDtorList() {
    static std::vector<llvm::GlobalVariable*> v;
    return v;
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

}
