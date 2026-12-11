// IRGeneratorObjects.cpp
#include <omniscript/Backends/llvm/IRGenerator.h>
#include <omniscript/Semantic/FunctionAttributes.h>

#include <string>
#include <vector>
#include <unordered_map>

namespace Omniscript {

// C2b (IRGeneratorTypes.cpp)
llvm::StructType* interfaceFatType(llvm::LLVMContext& context);

// Field default-value expressions per struct / class name, in field (LLVM element) order; a null entry means
// "no default". Filled by ConstructStructPrototype / ConstructClassPrototype, read by generateFunctionBody
// so every constructor stores the defaults at entry (K02, Y07).
std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>>& typeFieldDefaultExprs() {
    static std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>> m;
    return m;
}

// Class name -> name of its (single) base class. Filled by ConstructClassPrototype, read by generateFunctionBody so a
// derived constructor initialises its embedded base (defaults + Base.constructor) before its own body runs (step 4).
std::unordered_map<std::string, std::string>& classBaseNames() {
    static std::unordered_map<std::string, std::string> m;
    return m;
}

// Step 6c: vtable layout per polymorphic class (empty / absent for classes without virtual methods). Filled by
// ConstructClassPrototype (PrototypeStatements.cpp), read by generateFunctionBody / addMainFunction (IRGenFunctions.cpp).
//  classVTableSlots: slot index -> LLVM function name of the implementation ("" = abstract, null slot)
//  classVTableKeys:  slot index -> "method/paramCount" (what a virtual call (step 6d) looks the slot up by)
//  classVptrPaths:   GEP indices (after the leading 0) from a `Class*` to its hidden vptr field
std::unordered_map<std::string, std::vector<std::string>>& classVTableSlots() {
    static std::unordered_map<std::string, std::vector<std::string>> m;
    return m;
}
std::unordered_map<std::string, std::vector<std::string>>& classVTableKeys() {
    static std::unordered_map<std::string, std::vector<std::string>> m;
    return m;
}
std::unordered_map<std::string, std::vector<unsigned>>& classVptrPaths() {
    static std::unordered_map<std::string, std::vector<unsigned>> m;
    return m;
}

// Global instances are built from constants and never run a constructor, so their hidden __vptr is set in the
// initializer: returns `c` with the element at `path` (indices through nested structs, as for the GEP) replaced by `vt`.
static llvm::Constant* constantWithVptr(llvm::Constant* c, const std::vector<unsigned>& path, size_t depth, llvm::Constant* vt) {
    auto* st = llvm::dyn_cast<llvm::StructType>(c->getType());
    if (!st || depth >= path.size()) return c;
    std::vector<llvm::Constant*> elems;
    for (unsigned i = 0; i < st->getNumElements(); ++i) elems.push_back(c->getAggregateElement(i));
    const unsigned idx = path[depth];
    if (idx >= elems.size() || !elems[idx]) return c;
    elems[idx] = (depth + 1 == path.size()) ? vt : constantWithVptr(elems[idx], path, depth + 1, vt);
    return llvm::ConstantStruct::get(st, elems);
}

// Step 6d/6e: slot of `key` ("method/paramCount", destructor "~destructor/0") in class `cls`'s vtable; -1 when absent.
int findVTableSlot(const std::string& cls, const std::string& key) {
    auto it = classVTableKeys().find(cls);
    if (it == classVTableKeys().end()) return -1;
    for (size_t i = 0; i < it->second.size(); ++i) if (it->second[i] == key) return static_cast<int>(i);
    return -1;
}

// Step 6d/6e: loads the function pointer in vtable slot `slot` of the object `obj` (a `cls*`): GEP to the hidden
// __vptr (same path the constructors store through), load the vtable pointer, GEP the slot, load the function.
// nullptr when `cls` is not polymorphic or `obj` is not a pointer.
llvm::Value* loadVirtualSlot(llvm::IRBuilderBase& B, llvm::LLVMContext& ctx, const std::string& cls, size_t slot, llvm::Value* obj) {
    auto pit = classVptrPaths().find(cls);
    auto* st = llvm::StructType::getTypeByName(ctx, cls);
    if (pit == classVptrPaths().end() || !st || !obj || !obj->getType()->isPointerTy()) return nullptr;
    std::vector<llvm::Value*> idx{ B.getInt32(0) };
    for (unsigned i : pit->second) idx.push_back(B.getInt32(i));
    llvm::Type* ptrTy = llvm::PointerType::getUnqual(ctx);
    llvm::Value* vptrAddr = B.CreateInBoundsGEP(st, obj, idx, "vptr.addr");
    llvm::Value* vtable = B.CreateLoad(ptrTy, vptrAddr, "vtable");
    llvm::Value* slotAddr = B.CreateInBoundsGEP(ptrTy, vtable, { B.getInt64(slot) }, "vslot.addr");
    return B.CreateLoad(ptrTy, slotAddr, "vfn");
}

std::string instanceAliasTarget(const std::string& name);
std::string canonicalTypeName(const std::string& name);

namespace {
// LLVM struct types do not store field names, so names are recorded here when a struct is
// built from named members (currently module objects). getStructMemberIndex() reads this.
std::unordered_map<std::string, std::vector<std::string>>& structMemberNames() {
    static std::unordered_map<std::string, std::vector<std::string>> names;
    return names;
}

// With opaque pointers a pointer value no longer carries its pointee type, so recover the
// struct type from the allocation / global that produced it.
llvm::StructType* structTypeOfPointer(llvm::Value* ptr) {
    if (auto* alloca = llvm::dyn_cast<llvm::AllocaInst>(ptr)) {
        return llvm::dyn_cast<llvm::StructType>(alloca->getAllocatedType());
    }
    if (auto* global = llvm::dyn_cast<llvm::GlobalVariable>(ptr)) {
        return llvm::dyn_cast<llvm::StructType>(global->getValueType());
    }
    return nullptr;
}
} // namespace

llvm::Value* IRGenerator::createObjectInstance(
    const std::string& typeName,
    const std::string& varName,
    const std::vector<llvm::Value*>& args,
    bool isGlobal
)
{
    DEBUG_LOG("Creating instance of type: " + typeName);

    // An alias-qualified type name (`Str.String`, `L.List_X`) is not the name the LLVM struct was
    // created under (`String`, `Iter.List_X`). Resolve it the same way resolveLLVMType does.
    std::string resolvedName = typeName;
    if (!llvm::StructType::getTypeByName(*Context, resolvedName)) {
        std::vector<std::string> candidates;
        if (activeScope) {
            if (auto* st = llvm::dyn_cast_or_null<llvm::StructType>(activeScope->getType(typeName))) {
                if (st->hasName()) candidates.push_back(st->getName().str());
            }
        }
        const std::string target = instanceAliasTarget(typeName);
        if (!target.empty()) candidates.push_back(target);
        const std::string canon = canonicalTypeName(typeName);
        if (canon != typeName) candidates.push_back(canon);
        const size_t dot = typeName.rfind('.');
        if (dot != std::string::npos) candidates.push_back(typeName.substr(dot + 1));
        for (const auto& cand : candidates) {
            if (llvm::StructType::getTypeByName(*Context, cand)) {
                DEBUG_LOG("[createObjectInstance] '" + typeName + "' resolved to struct '" + cand + "'");
                resolvedName = cand;
                break;
            }
        }
    }

    if (llvm::StructType* structType = llvm::StructType::getTypeByName(*Context, resolvedName)) {
        DEBUG_LOG("Found struct type: " + resolvedName);
        return createStructInstance(resolvedName, varName, args, isGlobal);
    }

    console.reportError(Console::TYPE_ERROR, "Unknown type: " + typeName, FileSpan{});
    return nullptr;
}

void IRGenerator::createStructType(const std::string& name, const std::vector<llvm::Type*>& fieldTypes) {
    if (llvm::StructType::getTypeByName(*Context, name)) {
        DEBUG_LOG("Struct " + name + " already exists. Skipping creation.");
        return;
    }

    // `packed struct`: no padding between fields (see FunctionAttributes.h).
    const bool packed = isPackedStruct(name);
    llvm::StructType* structType = llvm::StructType::create(*Context, fieldTypes, name, packed);
    if (!structType) {
        console.reportError(Console::TYPE_ERROR, "Failed to create struct type: " + name, FileSpan{});
        return;
    }
    
    DEBUG_LOG("Created '" + debugType(structType) + "' struct type");
    DEBUG_LOG("[createStructType] registering '" + name + "' in scope '" + activeScope->getName() + "'");
    activeScope->addType(name, structType);

    DEBUG_LOG("Created struct prototype: " + name);
}

llvm::Value* IRGenerator::createStructInstance(
    const std::string& structName,
    const std::string& varName,
    const std::vector<llvm::Value*>& args,
    bool isGlobal) {
    

    // The AST flag defaults to true for every constructor call, so a local `let r = Res(n)` arrives
    // here marked global. Only a real global (no insert block) may take the constant-initializer path.
    const bool requestedGlobal = isGlobal;
    if (isGlobal && Builder->GetInsertBlock()) isGlobal = false;

    llvm::StructType* structType = llvm::StructType::getTypeByName(*Context, structName);
    if (!structType) {
        DEBUG_LOG("Struct type '" + structName + "' does not exist.");
        return nullptr;
    }

    // A declared constructor replaces "args are the field values".
    llvm::Function* ctor = nullptr;
    // false when `args` are the struct's default field values rather than constructor arguments
    // (a zero-argument `T()` on a struct with fields arrives with one value per field).
    bool ctorTakesArgs = true;
    llvm::Module* lookupMod = Builder->GetInsertBlock() ? Builder->GetInsertBlock()->getModule() : currentModule;
    if (!isGlobal && lookupMod) {
        const std::string prefix = structName + ".constructor";
        // Prefer the overload whose parameter types equal the argument types (`Buf(int)` vs `Buf(Buf&)`);
        // otherwise the first one with the right arity.
        llvm::Function* arityMatch = nullptr;
        // The call already bound one overload by its source types. Opaque pointers make `Arena*`, `char*` and `T&`
        // parameters identical here, so the checks below would take the first of them; use the bound one.
        if (!preferredCtorName_.empty()) {
            const size_t at = preferredCtorName_.find(".constructor");
            const std::string signature = at == std::string::npos ? preferredCtorName_ : preferredCtorName_.substr(at);
            for (llvm::Function& f : lookupMod->functions()) {
                if (f.arg_size() == args.size() + 1 && f.getName().starts_with(prefix) && f.getName().ends_with(signature)) {
                    ctor = &f;
                    break;
                }
            }
        }
        for (llvm::Function& f : lookupMod->functions()) {
            if (ctor) break;
            if (!f.getName().starts_with(prefix) || f.arg_size() != args.size() + 1) continue;
            if (!arityMatch) arityMatch = &f;
            bool exact = true;
            for (size_t i = 0; i < args.size(); ++i) {
                if (args[i] && args[i]->getType() != f.getFunctionType()->getParamType(static_cast<unsigned>(i + 1))) { exact = false; break; }
            }
            if (exact) { ctor = &f; break; }
        }
        if (!ctor) ctor = arityMatch;
        if (!ctor && args.size() == structType->getNumElements()) {
            for (llvm::Function& f : lookupMod->functions()) {
                if (f.getName().starts_with(prefix) && f.arg_size() == 1) { ctor = &f; ctorTakesArgs = false; break; }
            }
        }
    }

    size_t fieldCount = structType->getNumElements();
    if (!ctor && args.size() != fieldCount) {
         console.reportError(Console::TYPE_ERROR, "Mismatch: struct '" + structName + "' expects " +
                      std::to_string(fieldCount) + " fields, but got " +
                      std::to_string(args.size()) + " arguments.", FileSpan{});
        return nullptr;
    }

    // At global scope there is no insert block, so fall back to the current module.
    llvm::Module* module = Builder->GetInsertBlock()
        ? Builder->GetInsertBlock()->getModule()
        : currentModule;

    // === Global Instance ===
    if (isGlobal) {
        std::vector<llvm::Constant*> initVals;
        
        for (size_t i = 0; i < args.size(); ++i) {
            llvm::Value* arg = args[i];
            llvm::Type* expectedType = structType->getElementType(i);
            
            // Handle the case where arg might be a pointer to a struct that needs to be loaded
            if (auto* ptrType = llvm::dyn_cast<llvm::PointerType>(arg->getType())) {
                if (auto* globalVar = llvm::dyn_cast<llvm::GlobalVariable>(arg)) {
                    // If it's a global variable, use its initializer directly
                    if (globalVar->hasInitializer()) {
                        auto* initializer = globalVar->getInitializer();
                        if (initializer->getType() == expectedType) {
                            initVals.push_back(initializer);
                            continue;
                        }
                    }
                }
            }
            
            // Try to cast to constant directly
            auto* c = llvm::dyn_cast<llvm::Constant>(arg);
            if (!c) {
                console.reportError(Console::TYPE_ERROR, "Non-constant used in global initializer for field " + std::to_string(i) +
                    " of '" + varName + "' (struct '" + structName + "', value type '" + debugType(arg->getType()) + "')", FileSpan{});
                return nullptr;
            }
            
            // Verify type compatibility
            if (c->getType() != expectedType) {
                console.reportError(Console::TYPE_ERROR, "Type mismatch for field " + std::to_string(i) + 
                             " in struct '" + structName + "'", FileSpan{});
                return nullptr;
            }
            
            initVals.push_back(c);
        }

        llvm::Constant* initializer = llvm::ConstantStruct::get(structType, initVals);
        {
            // A polymorphic class: point the hidden __vptr at this class's vtable (no constructor runs for a global).
            auto pit = classVptrPaths().find(structName);
            if (pit != classVptrPaths().end() && !pit->second.empty()) {
                llvm::GlobalVariable* getOrCreateVTableGlobal(llvm::Module*, const std::string&);
                if (llvm::GlobalVariable* vt = getOrCreateVTableGlobal(module, structName)) {
                    initializer = constantWithVptr(initializer, pit->second, 0, vt);
                }
            }
        }

        llvm::GlobalVariable* globalVar = new llvm::GlobalVariable(
            *module,
            structType,
            false,
            llvm::GlobalValue::ExternalLinkage,
            initializer,
            varName
        );

        activeScope->set(varName, globalVar);
        return globalVar;
    }

    // === Local Instance ===
    if (!Builder->GetInsertBlock()) {
        console.reportError(Console::TYPE_ERROR, "Cannot create local instance '" + varName + "' outside a function", FileSpan{});
        return nullptr;
    }
    llvm::Function* func = Builder->GetInsertBlock()->getParent();
    llvm::BasicBlock& entryBlock = func->getEntryBlock();

    llvm::IRBuilder<> entryBuilder(&entryBlock, entryBlock.begin());
    // A named top-level `let h = D();` outlives __top_level__: it needs global storage so it can be destroyed when the
    // program ends. Hidden temporaries ("__...") and instances inside functions stay on the stack.
    llvm::Value* localVar = nullptr;
    if (requestedGlobal && dtorScopes_.empty() && func->getName() == "__top_level__" && !varName.empty() && varName.rfind("__", 0) != 0) {
        auto* gv = new llvm::GlobalVariable(*module, structType, false, llvm::GlobalValue::InternalLinkage,
                                            llvm::Constant::getNullValue(structType), varName);
        std::vector<llvm::GlobalVariable*>& globalDtorList();
        globalDtorList().push_back(gv);
        localVar = gv;
    } else {
        localVar = entryBuilder.CreateAlloca(structType, nullptr, varName);
    }

    // Stores `args` into the fields (defaults / field initialisers).
    auto storeFields = [&]() {
        for (size_t i = 0; i < fieldCount; ++i) {
            // The embedded base (element 0 of a derived class) is initialised by the constructor chain (its defaults
            // and Base.constructor), never from `args`: its "default value" is a null placeholder, and loading a
            // struct through it reads from null (a derived class with no fields of its own hits exactly this).
            if (i == 0 && ctor && classBaseNames().count(structName)) continue;
            llvm::Value* fieldPtr = Builder->CreateStructGEP(structType, localVar, i, 
                                                             varName + "_field" + std::to_string(i));
        
            llvm::Value* valueToStore = args[i];
            llvm::Type* expectedType = structType->getElementType(i);
        
            // If the argument is a pointer and we expect a value type, load it first
            if (valueToStore->getType()->isPointerTy() && !expectedType->isPointerTy()) {
                // In modern LLVM with opaque pointers, we need to specify the type to load
                valueToStore = Builder->CreateLoad(expectedType, valueToStore, 
                                                  varName + "_load_field" + std::to_string(i));
            }
        
            // A field initialiser may have another numeric width than the field (`P{ x: 1.0 }` with an f32 field,
            // an i32 into an i64 field, ...). Convert instead of storing a mismatched type.
            if (valueToStore->getType() != expectedType) {
                llvm::Type* from = valueToStore->getType();
                const std::string cname = varName + "_conv_field" + std::to_string(i);
                if (from->isFloatingPointTy() && expectedType->isFloatingPointTy()) {
                    valueToStore = Builder->CreateFPCast(valueToStore, expectedType, cname);
                } else if (from->isIntegerTy() && expectedType->isIntegerTy()) {
                    // Unsigned sources (u8/u16/u32 locals, params) must zero-extend; i1 (bool) never sign-extends.
                    // generateCast applies the same rule everywhere else (BUG-001).
                    valueToStore = generateCast(valueToStore, expectedType);
                    if (!valueToStore) return;
                } else if (from->isIntegerTy() && expectedType->isFloatingPointTy()) {
                    valueToStore = generateCast(valueToStore, expectedType);   // UIToFP for unsigned sources
                    if (!valueToStore) return;
                } else if (from->isFloatingPointTy() && expectedType->isIntegerTy()) {
                    valueToStore = Builder->CreateFPToSI(valueToStore, expectedType, cname);
                }
            }

            Builder->CreateStore(valueToStore, fieldPtr);
        }
    };

    if (ctor) {
        Builder->CreateStore(llvm::Constant::getNullValue(structType), localVar);
        if (!ctorTakesArgs) storeFields();   // field defaults first, then the user's constructor body runs
        std::vector<llvm::Value*> cargs{ localVar };
        auto* fty = ctor->getFunctionType();
        for (size_t i = 0; ctorTakesArgs && i < args.size(); ++i) {
            llvm::Value* v = args[i];
            llvm::Type* want = fty->getParamType(i + 1);
            if (v->getType() != want) { v = generateCast(v, want); if (!v) return nullptr; }
            cargs.push_back(v);
        }
        Builder->CreateCall(ctor, cargs);
        registerDtorLocal(localVar, structType);
        activeScope->set(varName, localVar);
        return localVar;
    }

    storeFields();

    DEBUG_LOG("Created local struct instance: " + varName);
    activeScope->set(varName, localVar);
    registerDtorLocal(localVar, structType);   // a struct with ~destructor() but no constructor is still destroyed at scope end
    return localVar;
}

llvm::Value* IRGenerator::loadMemberValue(const std::string& objectName, const std::string& memberName) { 
    llvm::Value* objectPtr = getVariable(objectName);
    if (!objectPtr) return nullptr;

    if (objectName.ends_with("_lookup")) {
        std::string enumName = objectName.substr(0, objectName.find("_lookup"));
        return getEnumValue(enumName, memberName);
    }

    if (!objectPtr->getType()->isPointerTy()) return nullptr;

    llvm::StructType* structType = structTypeOfPointer(objectPtr);
    if (!structType) return nullptr;

    return loadMemberFromStruct(objectPtr, structType, memberName);
}

llvm::Value* IRGenerator::loadMemberFromStruct(llvm::Value* structPtr, llvm::StructType* structType, const std::string& memberName) {
    int memberIndex = getStructMemberIndex(structType, memberName);
    if (memberIndex == -1) return nullptr;

    llvm::Value* memberPtr = Builder->CreateStructGEP(structType, structPtr, memberIndex);

    return Builder->CreateLoad(structType->getElementType(memberIndex), memberPtr);
}

llvm::Value* IRGenerator::loadMemberFromClass(llvm::Value* classPtr, llvm::StructType* classType, const std::string& memberName) {
    int memberIndex = getStructMemberIndex(classType, memberName);
    if (memberIndex == -1) return nullptr;

    llvm::Value* memberPtr = Builder->CreateStructGEP(classType, classPtr, memberIndex);

    return Builder->CreateLoad(classType->getElementType(memberIndex), memberPtr);
}

int IRGenerator::getStructMemberIndex(llvm::StructType* structType, const std::string& memberName) {
    if (!structType || !structType->hasName()) return -1;

    auto it = structMemberNames().find(structType->getName().str());
    if (it == structMemberNames().end()) return -1;

    const auto& names = it->second;
    for (size_t i = 0; i < names.size() && i < structType->getNumElements(); i++) {
        if (names[i] == memberName) {
            return static_cast<int>(i);
        }
    }

    return -1;
}

void IRGenerator::setMemberValue(
    llvm::Value* object, 
    const std::string& memberName, 
    llvm::Value* newValue
) {
    return;
}

llvm::Value* IRGenerator::createModuleObject(
    const std::string& moduleName,
    const std::unordered_map<std::string, llvm::Value*>& members
) {
    llvm::LLVMContext& ctx = Builder->getContext();
    llvm::Module* mod = currentModule;

    DEBUG_LOG("Creating module object: " + moduleName);

    std::vector<llvm::Type*> memberTypes;
    std::vector<llvm::Value*> memberValues;
    std::vector<std::string> memberNames;

    for (const auto& [key, val] : members) {
        memberTypes.push_back(val->getType());
        memberValues.push_back(val);
        memberNames.push_back(key);
    }

    if (llvm::StructType::getTypeByName(*Context, moduleName)) {
        console.reportError(Console::SEMANTIC_ERROR, "Cannot create module " + moduleName + " as a symbol with the name '" + moduleName + "' already exists in the scope.", FileSpan{});
        return nullptr;
    }
    
    createStructType(moduleName, memberTypes);
    structMemberNames()[moduleName] = memberNames;

    llvm::Value* moduleInstance = createObjectInstance(
        moduleName,
        moduleName,
        memberValues,
        true
    );

    DEBUG_LOG("Module struct instance created: " + moduleName);

    return moduleInstance;
}

// Integer widening is signed by default (Omniscript's Int8..Int64). LLVM integer types carry no
// signedness, so unsigned sources need the caller to say so: to support that, declare
// `generateCast(llvm::Value*, llvm::Type*, bool srcIsSigned)` in IRGenerator.h and turn this
// local into that parameter.
llvm::Value* IRGenerator::generateCast(llvm::Value* src, llvm::Type* destType, bool srcUnsigned) {
    const bool srcIsSigned = !(srcUnsigned || unsignedValues.count(src) > 0);
    // Todo:: add a bitcast omniscript expression
    llvm::Type* srcType = src->getType();

    if (srcType == destType) {
        DEBUG_LOG("No cast needed; source and destination types match.");
        return src;
    }

    // Nullable<T> is lowered as the literal struct { i1 hasValue, T value } (see resolveLLVMType).
    // Wrap into it: `null` -> { false, zeroinit }, and a T (or something castable to T) -> { true, T }.
    // The reverse (unwrapping) is deliberately NOT done here: it needs an explicit null check.
    if (auto* destStruct = llvm::dyn_cast<llvm::StructType>(destType);
        destStruct && !destStruct->hasName() && destStruct->getNumElements() == 2 &&
        destStruct->getElementType(0)->isIntegerTy(1)) {
        llvm::Type* innerTy = destStruct->getElementType(1);
        llvm::Value* wrapped = llvm::UndefValue::get(destStruct);

        if (llvm::isa<llvm::ConstantPointerNull>(src)) {
            wrapped = Builder->CreateInsertValue(wrapped, Builder->getInt1(false), 0, "nullable_null");
            wrapped = Builder->CreateInsertValue(wrapped, llvm::Constant::getNullValue(innerTy), 1, "nullable_zero");
            return wrapped;
        }

        llvm::Value* inner = generateCast(src, innerTy);
        if (!inner) return nullptr;
        wrapped = Builder->CreateInsertValue(wrapped, Builder->getInt1(true), 0, "nullable_flag");
        wrapped = Builder->CreateInsertValue(wrapped, inner, 1, "nullable_value");
        return wrapped;
    }

    if (srcType->isIntegerTy() && destType->isIntegerTy()) {
        unsigned srcBits = srcType->getIntegerBitWidth();
        unsigned destBits = destType->getIntegerBitWidth();
        if (destBits > srcBits) {
            // i1 is a bool: it is never negative, so it always zero-extends.
            if (srcIsSigned && srcBits > 1) {
                return Builder->CreateSExt(src, destType, "sext");
            }
            return Builder->CreateZExt(src, destType, "zext");
        } else if (destBits < srcBits) {
            return Builder->CreateTrunc(src, destType, "trunc");
        } else {
            return src;
        }
    }

    if (srcType->isIntegerTy() && destType->isFloatingPointTy()) {
        return srcIsSigned ? Builder->CreateSIToFP(src, destType, "sitofp")
                           : Builder->CreateUIToFP(src, destType, "uitofp");
    }

    if (srcType->isFloatingPointTy() && destType->isIntegerTy()) {
        // Here "signed" describes the destination, but callers only know one flag; the
        // destination's signedness is not available, so this follows the same flag.
        return srcIsSigned ? Builder->CreateFPToSI(src, destType, "fptosi")
                           : Builder->CreateFPToUI(src, destType, "fptoui");
    }

    if (srcType->isFloatingPointTy() && destType->isFloatingPointTy()) {
        unsigned srcBits = srcType->getPrimitiveSizeInBits();
        unsigned destBits = destType->getPrimitiveSizeInBits();
        if (destBits > srcBits) {
            return Builder->CreateFPExt(src, destType, "fpext");
        } else {
            return Builder->CreateFPTrunc(src, destType, "fptrunc");
        }
    }

    if (srcType->isPointerTy() && destType->isPointerTy()) {
        if (srcType->getPointerAddressSpace() != destType->getPointerAddressSpace()) {
            console.reportError(Console::TYPE_ERROR, "Pointer cast across address spaces is invalid.", FileSpan{});
            return nullptr;
        }
        return Builder->CreateBitCast(src, destType, "ptrcast");
    }

    // ✅ NEW: Cast from integer to pointer (e.g., 12 as void*)
    if (srcType->isIntegerTy() && destType->isPointerTy()) {
        return Builder->CreateIntToPtr(src, destType, "inttoptr");
    }

    // ✅ NEW: Cast from pointer to integer (optional reverse)
    if (srcType->isPointerTy() && destType->isIntegerTy()) {
        return Builder->CreatePtrToInt(src, destType, "ptrtoint");
    }

    // Cast from void* (i8*) to function pointer type
    if (srcType->isPointerTy() && destType->isFunctionTy()) {
        llvm::PointerType* funcPtrType = llvm::PointerType::getUnqual(*Context);
        return Builder->CreateBitCast(src, funcPtrType, "void_to_func_ptrcast");
    }

    // Cast from an integer (e.g. an address read from a firmware table) to a function pointer type.
    // Function pointers are opaque `ptr` values, so this is an inttoptr to the unqualified pointer type.
    if (srcType->isIntegerTy() && destType->isFunctionTy()) {
        return Builder->CreateIntToPtr(src, llvm::PointerType::getUnqual(*Context), "int_to_func_ptr");
    }

    // Cast from function pointer to void*
    if (srcType->isFunctionTy() && destType->isPointerTy()) {
        llvm::PointerType* srcPtrType = llvm::PointerType::getUnqual(*Context);
        return Builder->CreateBitCast(src, destType, "func_to_void_ptrcast");
    }

    // C2b: a null pointer (`nullptr`, `null`) becomes a null interface pointer { null, null }.
    if (srcType->isPointerTy() && llvm::isa<llvm::ConstantPointerNull>(src) &&
        destType == interfaceFatType(*Context)) {
        return llvm::ConstantAggregateZero::get(destType);
    }

    // Aggregates evaluate to their address (e.g. `ptr[i]` yields a GEP, a local struct yields its alloca).
    // Casting such a pointer to a struct/array destination means "copy the value it points to", so load it.
    // `null` is excluded: loading through a null pointer would be a runtime fault, not a copy.
    if (srcType->isPointerTy() && (destType->isStructTy() || destType->isArrayTy()) &&
        !llvm::isa<llvm::ConstantPointerNull>(src)) {
        return Builder->CreateLoad(destType, src, "agg.copy");
    }

    // Array-to-pointer decay: `T[N]` used where `T*` is expected. getVariable loads a fixed array
    // by value; hand back the address that load came from (no copy, so writes through the pointer
    // reach the real array) and drop the now-dead whole-array load.
    if (srcType->isArrayTy() && destType->isPointerTy()) {
        if (auto* ld = llvm::dyn_cast<llvm::LoadInst>(src)) {
            llvm::Value* addr = ld->getPointerOperand();
            if (ld->use_empty()) ld->eraseFromParent();
            return addr;
        }
    }

    // A closure ({ code, env }) cannot become a plain fn pointer. generateCast has no source span, so the message
    // names the cause; the call that passed the closure is reported right after it with its span.
    if (srcType->isStructTy() && destType->isPointerTy()) {
        auto* srcStruct = llvm::cast<llvm::StructType>(srcType);
        if (srcStruct->hasName() && srcStruct->getName().str().rfind("omni.closure", 0) == 0) {
            console.reportError(Console::TYPE_ERROR,
                "A closure cannot be converted to a plain function type (fn): it carries captured variables a plain fn "
                "pointer cannot hold. Declare the parameter as 'closure(...) => ...', or pass a plain function.",
                FileSpan{});
            return nullptr;
        }
    }

    console.reportError(Console::TYPE_ERROR, "Unsupported cast from '" + debugType(srcType) + "' to '" + debugType(destType) + "'", FileSpan{});
    return nullptr;
}

} // namespace Omniscript