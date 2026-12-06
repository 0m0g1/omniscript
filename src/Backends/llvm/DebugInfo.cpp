// src/Backends/LLVM/DebugInfo.cpp
#include <omniscript/Backends/LLVM/DebugInfo.h>

#include <llvm/BinaryFormat/Dwarf.h>
#include <llvm/IR/DataLayout.h>
#include <llvm/IR/Function.h>
#include <llvm/IR/GlobalVariable.h>
#include <llvm/IR/Instructions.h>

#include <algorithm>
#include <cctype>
#include <filesystem>
#include <string>
#include <vector>

namespace Omniscript {

namespace {

unsigned clampToUnsigned(size_t value) {
    if (value == static_cast<size_t>(-1)) return 0;
    return static_cast<unsigned>(std::min<size_t>(value, 0xFFFFFFu));
}

// Best-effort DebugTypeHint from an Omniscript type spelling ("u8", "bool", "char", "UI.Node*", ...).
DebugTypeHint hintFromName(const std::string& name) {
    DebugTypeHint hint;
    hint.name = name;
    if (name.empty() || name.back() == '*') return hint;
    hint.isBool = name == "bool";
    hint.isChar = name == "char" || name == "char16" || name == "char32";
    hint.isUnsigned = name == "size_t" || name == "usize" ||
                      (name.size() > 1 && name[0] == 'u' && std::isdigit(static_cast<unsigned char>(name[1]))) ||
                      name.rfind("uint", 0) == 0 || name.rfind("UInt", 0) == 0;
    return hint;
}

} // namespace

DebugInfo::DebugInfo(llvm::Module& module, const std::string& mainFile, bool optimized)
    : module_(module), builder_(module), mainFile_(mainFile), optimized_(optimized) {
    // Without this flag LLVM drops all debug info as "version mismatch".
    module_.addModuleFlag(llvm::Module::Warning, "Debug Info Version", llvm::DEBUG_METADATA_VERSION);
    if (module_.getTargetTriple().isWindowsMSVCEnvironment()) {
        module_.addModuleFlag(llvm::Module::Warning, "CodeView", 1u);   // MSVC targets: CodeView/PDB
    } else {
        module_.addModuleFlag(llvm::Module::Max, "Dwarf Version", 4u);  // MinGW, Linux, macOS: DWARF
    }

    llvm::DIFile* mainDI = fileFor(mainFile_.empty() ? std::string("<stdin>") : mainFile_);
    // C11 is the closest language for lldb: it evaluates `print x` with its C support.
    unit_ = builder_.createCompileUnit(llvm::DISourceLanguageName(llvm::dwarf::DW_LANG_C11), mainDI,
                                       "Omniscript", optimized_, "", 0);
}

DebugInfo::~DebugInfo() = default;

llvm::DIFile* DebugInfo::fileFor(const std::string& path) {
    const std::string key = path.empty() ? mainFile_ : path;
    if (auto it = files_.find(key); it != files_.end()) return it->second;

    llvm::DIFile* file = nullptr;
    if (key.empty() || key == "-" || key == "<stdin>") {
        file = builder_.createFile("<stdin>", "");
    } else {
        std::filesystem::path p(key);
        std::error_code ec;
        auto absolute = std::filesystem::absolute(p, ec);
        if (!ec) p = absolute.lexically_normal();
        file = builder_.createFile(p.filename().string(), p.parent_path().string());
    }
    files_[key] = file;
    return file;
}

void DebugInfo::noteFunction(const std::string& linkageName, const std::string& displayName, const FileSpan& span) {
    notes_[linkageName] = FunctionNote{displayName, span};
}

llvm::DISubprogram* DebugInfo::subprogramFor(llvm::Function* function, const FileSpan& span) {
    if (auto* existing = function->getSubprogram()) return existing;

    std::string display = function->getName().str();
    FileSpan where = span;
    if (auto it = notes_.find(display); it != notes_.end()) {
        if (!it->second.display.empty()) display = it->second.display;
        if (it->second.span.hasPosition()) where = it->second.span;
    }

    llvm::DIFile* file = fileFor(where.hasPosition() ? where.start.filePath : mainFile_);
    const unsigned line = where.hasPosition() ? clampToUnsigned(where.start.line) : 1u;

    llvm::DISubroutineType* type =
        builder_.createSubroutineType(builder_.getOrCreateTypeArray(llvm::ArrayRef<llvm::Metadata*>()));

    unsigned flags = static_cast<unsigned>(llvm::DISubprogram::SPFlagDefinition);
    if (optimized_) flags |= static_cast<unsigned>(llvm::DISubprogram::SPFlagOptimized);
    if (function->hasLocalLinkage()) flags |= static_cast<unsigned>(llvm::DISubprogram::SPFlagLocalToUnit);

    llvm::DISubprogram* subprogram = builder_.createFunction(
        file, display, function->getName(), file, line, type, line, llvm::DINode::FlagPrototyped,
        static_cast<llvm::DISubprogram::DISPFlags>(flags));
    function->setSubprogram(subprogram);
    function->addFnAttr("frame-pointer", "all");   // reliable stack walking in lldb
    return subprogram;
}

llvm::DIScope* DebugInfo::scopeIn(llvm::DISubprogram* subprogram, llvm::DIFile* file) {
    if (!file || file == subprogram->getFile()) return subprogram;
    const auto key = std::make_pair(static_cast<llvm::DIScope*>(subprogram), file);
    if (auto it = fileScopes_.find(key); it != fileScopes_.end()) return it->second;
    llvm::DIScope* scope = builder_.createLexicalBlockFile(subprogram, file);   // code from an `include`d file
    fileScopes_[key] = scope;
    return scope;
}

llvm::DIScope* DebugInfo::scopeFor(llvm::DISubprogram* subprogram, llvm::DIFile* file) {
    if (!blocks_.empty() && blocks_.back().subprogram == subprogram) {
        llvm::DIScope* top = blocks_.back().scope;
        if (!file || file == top->getFile()) return top;
        const auto key = std::make_pair(top, file);
        if (auto it = fileScopes_.find(key); it != fileScopes_.end()) return it->second;
        llvm::DIScope* scope = builder_.createLexicalBlockFile(top, file);
        fileScopes_[key] = scope;
        return scope;
    }
    return scopeIn(subprogram, file);
}

void DebugInfo::beginBlock(llvm::Function* function, const FileSpan& span) {
    if (!function) return;
    llvm::DISubprogram* subprogram = subprogramFor(function, span);
    llvm::DIScope* parent = (!blocks_.empty() && blocks_.back().subprogram == subprogram) ? blocks_.back().scope
                                                                                          : static_cast<llvm::DIScope*>(subprogram);
    if (!span.hasPosition()) {   // keep push/pop symmetric without a new scope
        blocks_.push_back({subprogram, parent});
        return;
    }
    llvm::DIFile* file = fileFor(span.start.filePath);
    llvm::DILexicalBlock* block = builder_.createLexicalBlock(parent, file, clampToUnsigned(span.start.line),
                                                              clampToUnsigned(span.start.col));
    blocks_.push_back({subprogram, block});
}

void DebugInfo::endBlock() {
    if (!blocks_.empty()) blocks_.pop_back();
}

void DebugInfo::noteStruct(const std::string& llvmName, const std::string& displayName,
                           const std::vector<std::string>& memberNames, const std::vector<std::string>& memberTypeNames,
                           const FileSpan& span) {
    if (llvmName.empty()) return;
    structNotes_[llvmName] = StructNote{displayName, memberNames, memberTypeNames, span};
    structAliases_[llvmName] = llvmName;
    if (!displayName.empty()) structAliases_[displayName] = llvmName;
}

llvm::DebugLoc DebugInfo::enterFunction(llvm::Function* function, const FileSpan& fallbackSpan) {
    llvm::DISubprogram* subprogram = subprogramFor(function, fallbackSpan);
    return llvm::DebugLoc(llvm::DILocation::get(module_.getContext(), subprogram->getLine(), 0, subprogram));
}

llvm::DebugLoc DebugInfo::locationFor(llvm::Function* function, const FileSpan& span) {
    if (!function || !span.hasPosition()) return llvm::DebugLoc();
    llvm::DISubprogram* subprogram = subprogramFor(function, span);
    llvm::DIScope* scope = scopeFor(subprogram, fileFor(span.start.filePath));
    return llvm::DebugLoc(llvm::DILocation::get(module_.getContext(), clampToUnsigned(span.start.line),
                                                clampToUnsigned(span.start.col), scope));
}

// ---- types ----------------------------------------------------------------------------------

llvm::DIType* DebugInfo::typeFor(llvm::Type* type, const DebugTypeHint& hint) {
    if (!type || type->isVoidTy()) return nullptr;
    if (auto* st = llvm::dyn_cast<llvm::StructType>(type)) return buildStruct(st, hint);   // cached per LLVM struct
    const std::string key = hint.name + (hint.isUnsigned ? "|u" : "|s") + (hint.isBool ? "b" : "") + (hint.isChar ? "c" : "");
    const auto cacheKey = std::make_pair(type, key);
    if (auto it = types_.find(cacheKey); it != types_.end()) return it->second;
    llvm::DIType* built = buildType(type, hint);
    types_[cacheKey] = built;
    return built;
}

llvm::DIType* DebugInfo::buildType(llvm::Type* type, const DebugTypeHint& hint) {
    const llvm::DataLayout& dl = module_.getDataLayout();

    if (auto* it = llvm::dyn_cast<llvm::IntegerType>(type)) {
        const uint64_t bits = it->getBitWidth();
        if (bits == 1 || hint.isBool) {
            return builder_.createBasicType(hint.name.empty() ? "bool" : hint.name, 8, llvm::dwarf::DW_ATE_boolean);
        }
        const uint64_t size = std::max<uint64_t>(bits, 8);
        if (hint.isChar) {
            const unsigned enc = bits == 8 ? llvm::dwarf::DW_ATE_unsigned_char : llvm::dwarf::DW_ATE_UTF;
            return builder_.createBasicType(hint.name.empty() ? "char" : hint.name, size, enc);
        }
        const unsigned enc = hint.isUnsigned ? llvm::dwarf::DW_ATE_unsigned : llvm::dwarf::DW_ATE_signed;
        const std::string fallback = std::string(hint.isUnsigned ? "u" : "i") + std::to_string(bits);
        return builder_.createBasicType(hint.name.empty() ? fallback : hint.name, size, enc);
    }

    if (type->isFloatingPointTy()) {
        const uint64_t size = dl.getTypeStoreSizeInBits(type);
        std::string fallback = size == 32 ? "float" : size == 64 ? "double" : "f" + std::to_string(size);
        return builder_.createBasicType(hint.name.empty() ? fallback : hint.name, size, llvm::dwarf::DW_ATE_float);
    }

    if (type->isPointerTy()) {
        // Opaque pointers carry no pointee; the Omniscript spelling ("T*") recovers it for char and named structs.
        llvm::DIType* pointee = pointeeFor(hint.name);
        return builder_.createPointerType(pointee, dl.getPointerSizeInBits(0), 0, std::nullopt, pointee ? std::string() : hint.name);
    }

    if (auto* at = llvm::dyn_cast<llvm::ArrayType>(type)) {
        llvm::DIType* element = typeFor(at->getElementType(), DebugTypeHint{});
        if (!element) return nullptr;
        const uint64_t size = dl.getTypeAllocSizeInBits(type);
        const int64_t lo = 0;
        const int64_t count = static_cast<int64_t>(at->getNumElements());
        llvm::Metadata* subrange = builder_.getOrCreateSubrange(lo, count);
        return builder_.createArrayType(size, 0, element, builder_.getOrCreateArray({subrange}));
    }

    // Anything else (vectors, target types): an opaque blob of the right size.
    if (type->isSized()) {
        return builder_.createBasicType(hint.name.empty() ? "opaque" : hint.name, dl.getTypeAllocSizeInBits(type),
                                        llvm::dwarf::DW_ATE_unsigned);
    }
    return nullptr;
}

llvm::DIType* DebugInfo::pointeeFor(const std::string& hintName) {
    std::string base = hintName;
    while (!base.empty() && base.back() == ' ') base.pop_back();
    if (base.size() < 2 || base.back() != '*') return nullptr;
    base.pop_back();
    while (!base.empty() && base.back() == ' ') base.pop_back();
    if (base.empty() || base.back() == '*') return nullptr;   // T** and deeper stay untyped

    if (base == "char") return builder_.createBasicType("char", 8, llvm::dwarf::DW_ATE_unsigned_char);   // lldb prints char* as text
    if (base == "bool") return builder_.createBasicType("bool", 8, llvm::dwarf::DW_ATE_boolean);
    if (base == "f32" || base == "float") return builder_.createBasicType("float", 32, llvm::dwarf::DW_ATE_float);
    if (base == "f64" || base == "double") return builder_.createBasicType("double", 64, llvm::dwarf::DW_ATE_float);
    for (const char* prefix : {"uint", "int", "u", "i"}) {   // u8 / i32 / uint64 / int16 ...
        const std::string p(prefix);
        if (base.size() > p.size() && base.compare(0, p.size(), p) == 0) {
            const std::string digits = base.substr(p.size());
            if (digits == "8" || digits == "16" || digits == "32" || digits == "64") {
                const bool isUnsigned = p[0] == 'u';
                return builder_.createBasicType(base, static_cast<uint64_t>(std::stoi(digits)),
                                                isUnsigned ? llvm::dwarf::DW_ATE_unsigned : llvm::dwarf::DW_ATE_signed);
            }
        }
    }

    std::string llvmName = base;
    if (auto it = structAliases_.find(base); it != structAliases_.end()) llvmName = it->second;
    if (llvm::StructType* st = llvm::StructType::getTypeByName(module_.getContext(), llvmName)) {
        DebugTypeHint hint;
        hint.name = base;
        return buildStruct(st, hint);
    }
    return nullptr;
}

llvm::DIType* DebugInfo::buildStruct(llvm::StructType* st, const DebugTypeHint& hint) {
    if (auto it = structs_.find(st); it != structs_.end()) return it->second;
    if (st->isOpaque() || !st->isSized()) return nullptr;

    const llvm::DataLayout& dl = module_.getDataLayout();
    const llvm::StructLayout* layout = dl.getStructLayout(st);
    const StructNote* note = nullptr;
    if (st->hasName()) {
        if (auto it = structNotes_.find(st->getName().str()); it != structNotes_.end()) note = &it->second;
    }

    std::string name = (!hint.name.empty() && hint.name.back() != '*') ? hint.name
                       : (note && !note->display.empty()) ? note->display
                       : st->hasName() ? st->getName().str() : std::string("tuple");
    const bool placed = note && note->span.hasPosition();
    llvm::DIFile* file = fileFor(placed ? note->span.start.filePath : mainFile_);
    const unsigned line = placed ? clampToUnsigned(note->span.start.line) : 0u;

    // A member may point back at this struct (lists, trees, parents), so the struct node is created first, without
    // members, and filled in afterwards with replaceArrays: that is the DIBuilder way to close a cycle (a temporary
    // node + replaceTemporary leaves the cycle unresolved: "All nodes should be resolved!"). The unique identifier keeps
    // two structs that look alike from being merged into one node.
    llvm::DICompositeType* real = builder_.createStructType(unit_, name, file, line, layout->getSizeInBits(), 0,
                                                            llvm::DINode::FlagZero, nullptr, llvm::DINodeArray(), 0, nullptr,
                                                            st->hasName() ? st->getName().str() : std::string());
    structs_[st] = real;

    std::vector<llvm::Metadata*> members;
    for (unsigned i = 0; i < st->getNumElements(); ++i) {
        llvm::Type* elementType = st->getElementType(i);
        DebugTypeHint memberHint;
        if (note && i < note->memberTypes.size()) memberHint = hintFromName(note->memberTypes[i]);
        llvm::DIType* memberType = typeFor(elementType, memberHint);
        if (!memberType) continue;
        std::string memberName = (note && i < note->members.size()) ? note->members[i] : std::string();
        if (memberName.empty()) memberName = "field" + std::to_string(i);
        members.push_back(builder_.createMemberType(real, memberName, file, line, dl.getTypeAllocSizeInBits(elementType), 0,
                                                    layout->getElementOffsetInBits(i), llvm::DINode::FlagZero, memberType));
    }
    builder_.replaceArrays(real, builder_.getOrCreateArray(members));
    structs_[st] = real;
    return real;
}

// ---- variables ------------------------------------------------------------------------------

void DebugInfo::declare(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                        unsigned argNo, const DebugTypeHint& hint, const FileSpan& span) {
    if (!storage || name.empty() || !builder.GetInsertBlock()) return;
    if (name.size() > 2 && name[0] == '_' && name[1] == '_') return;   // compiler temporaries (__sw1, ...) stay out of the Variables panel
    llvm::Function* function = storage->getFunction();
    if (!function) return;

    llvm::DISubprogram* subprogram = subprogramFor(function, span);
    llvm::DIFile* file = span.hasPosition() ? fileFor(span.start.filePath) : subprogram->getFile();
    const unsigned line = span.hasPosition() ? clampToUnsigned(span.start.line) : subprogram->getLine();
    const unsigned column = span.hasPosition() ? clampToUnsigned(span.start.col) : 0u;
    llvm::DIType* type = typeFor(storage->getAllocatedType(), hint);

    llvm::DIScope* scope = argNo ? scopeIn(subprogram, file) : scopeFor(subprogram, file);   // locals live in the open block
    llvm::DILocalVariable* variable =
        argNo ? builder_.createParameterVariable(subprogram, name, argNo, file, line, type, true)
              : builder_.createAutoVariable(scope, name, file, line, type, true);
    llvm::DILocation* location = llvm::DILocation::get(module_.getContext(), line, column, scope);
    builder_.insertDeclare(storage, variable, builder_.createExpression(), location, builder.GetInsertBlock());
}

void DebugInfo::declareParameter(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                                 unsigned argNo, const DebugTypeHint& hint, const FileSpan& span) {
    declare(builder, storage, name, argNo, hint, span);
}

void DebugInfo::declareLocal(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                             const DebugTypeHint& hint, const FileSpan& span) {
    declare(builder, storage, name, 0, hint, span);
}

void DebugInfo::declareGlobal(llvm::GlobalVariable* global, const std::string& name, const DebugTypeHint& hint,
                              const FileSpan& span) {
    if (!global || name.empty()) return;
    llvm::DIFile* file = fileFor(span.hasPosition() ? span.start.filePath : mainFile_);
    const unsigned line = span.hasPosition() ? clampToUnsigned(span.start.line) : 0u;
    llvm::DIType* type = typeFor(global->getValueType(), hint);
    auto* expression = builder_.createGlobalVariableExpression(unit_, name, global->getName(), file, line, type,
                                                               global->hasLocalLinkage());
    global->addDebugInfo(expression);
}

// ---- finalize -------------------------------------------------------------------------------

void DebugInfo::finalize() {
    // The verifier rejects an instruction whose location belongs to another function's subprogram, and a
    // function with a subprogram whose call has no location. Code is generated while other bodies are in
    // progress (lazy generic instances, global init, entry stubs), so repair instead of trusting every
    // call site: foreign / missing locations take the previous instruction's, or the function's line.
    llvm::LLVMContext& ctx = module_.getContext();
    for (llvm::Function& function : module_) {
        if (function.isDeclaration()) continue;
        llvm::DISubprogram* subprogram = function.getSubprogram();
        llvm::DebugLoc last;
        for (llvm::BasicBlock& block : function) {
            for (llvm::Instruction& inst : block) {
                if (!subprogram) {
                    if (inst.getDebugLoc()) inst.setDebugLoc(llvm::DebugLoc());
                    continue;
                }
                llvm::DebugLoc loc = inst.getDebugLoc();
                const bool ok = loc && loc.get() && loc->getScope() && loc->getScope()->getSubprogram() == subprogram;
                if (ok) {
                    last = loc;
                    continue;
                }
                inst.setDebugLoc(last ? last
                                      : llvm::DebugLoc(llvm::DILocation::get(ctx, subprogram->getLine(), 0, subprogram)));
            }
        }
    }
    builder_.finalize();
}

} // namespace Omniscript