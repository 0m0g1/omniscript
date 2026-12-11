// include/omniscript/Backends/LLVM/DebugInfo.h
#pragma once

#include <omniscript/Core/FileSpan.h>

#include <llvm/IR/DIBuilder.h>
#include <llvm/IR/DebugInfoMetadata.h>
#include <llvm/IR/DebugLoc.h>
#include <llvm/IR/IRBuilder.h>
#include <llvm/IR/Module.h>

#include <map>
#include <memory>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace Omniscript {

// What the IR generator knows about an Omniscript type that the LLVM type alone does not say
// (opaque pointers and signless integers lose it). Built by makeDebugTypeHint().
struct DebugTypeHint {
    std::string name;          // Omniscript spelling: "int", "u8", "string", "Point", ...
    bool isUnsigned = false;
    bool isBool = false;
    bool isChar = false;
};

// Wraps llvm::DIBuilder. Every LLVM-version-sensitive debug-info call lives in DebugInfo.cpp.
//
// Subprograms are created lazily: the first time code is emitted into a function (a user function,
// a method, __top_level__, a generic instance) it gets a DISubprogram, so no call site has to
// register functions up front. noteFunction() only improves the name/line that lazy creation uses.
class DebugInfo {
public:
    DebugInfo(llvm::Module& module, const std::string& mainFile, bool optimized);
    ~DebugInfo();

    DebugInfo(const DebugInfo&) = delete;
    DebugInfo& operator=(const DebugInfo&) = delete;

    // Display name and declaration span for a function, keyed by its LLVM (mangled) name.
    void noteFunction(const std::string& linkageName, const std::string& displayName, const FileSpan& span);

    // Member names (and, optionally, Omniscript type spellings such as "char*" or "UI.Node*") of a struct/class,
    // keyed by its LLVM struct name. Vectors are aligned to the LLVM element indices (use "" for hidden fields such
    // as a vtable pointer). Call when the struct is declared, before any variable of that type is emitted.
    void noteStruct(const std::string& llvmName, const std::string& displayName,
                    const std::vector<std::string>& memberNames, const std::vector<std::string>& memberTypeNames,
                    const FileSpan& span);

    // Lexical blocks (loop bodies, if/else branches, plain { } blocks): between beginBlock and endBlock, locations
    // and locals declared inside `function` belong to the block. Always pair them (endBlock on every exit path).
    void beginBlock(llvm::Function* function, const FileSpan& span);
    void endBlock();

    // Location to use while emitting the entry of `function` (its declaration line).
    llvm::DebugLoc enterFunction(llvm::Function* function, const FileSpan& fallbackSpan);

    // Location for code emitted for `span` inside `function`; empty if the span has no position
    // (the caller then keeps the location it already has).
    llvm::DebugLoc locationFor(llvm::Function* function, const FileSpan& span);

    // dbg.declare for a parameter / local whose storage is `storage`; inserted at the end of the builder's
    // current block.
    void declareParameter(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                          unsigned argNo, const DebugTypeHint& hint, const FileSpan& span);
    void declareLocal(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                      const DebugTypeHint& hint, const FileSpan& span);
    void declareGlobal(llvm::GlobalVariable* global, const std::string& name, const DebugTypeHint& hint,
                       const FileSpan& span);

    // Call once, after ALL code is generated (including addMainFunction) and before verifyModule:
    // repairs missing / foreign locations, then DIBuilder::finalize().
    void finalize();

private:
    struct FunctionNote {
        std::string display;
        FileSpan span;
    };
    struct StructNote {
        std::string display;
        std::vector<std::string> members;
        std::vector<std::string> memberTypes;
        FileSpan span;
    };
    struct BlockFrame {
        llvm::DISubprogram* subprogram;
        llvm::DIScope* scope;
    };

    llvm::DIFile* fileFor(const std::string& path);
    llvm::DISubprogram* subprogramFor(llvm::Function* function, const FileSpan& span);
    llvm::DIScope* scopeIn(llvm::DISubprogram* subprogram, llvm::DIFile* file);
    llvm::DIScope* scopeFor(llvm::DISubprogram* subprogram, llvm::DIFile* file);   // innermost open block, else scopeIn
    llvm::DIType* pointeeFor(const std::string& pointerHintName);
    llvm::DIType* buildStruct(llvm::StructType* type, const DebugTypeHint& hint);
    llvm::DIType* typeFor(llvm::Type* type, const DebugTypeHint& hint);
    llvm::DIType* buildType(llvm::Type* type, const DebugTypeHint& hint);
    void declare(llvm::IRBuilder<>& builder, llvm::AllocaInst* storage, const std::string& name,
                 unsigned argNo, const DebugTypeHint& hint, const FileSpan& span);

    llvm::Module& module_;
    llvm::DIBuilder builder_;
    llvm::DICompileUnit* unit_ = nullptr;
    std::string mainFile_;
    bool optimized_ = false;

    std::unordered_map<std::string, llvm::DIFile*> files_;
    std::map<std::pair<llvm::DIScope*, llvm::DIFile*>, llvm::DIScope*> fileScopes_;
    std::unordered_map<std::string, FunctionNote> notes_;
    std::map<std::pair<llvm::Type*, std::string>, llvm::DIType*> types_;
    std::unordered_map<llvm::StructType*, llvm::DIType*> structs_;
    std::unordered_map<std::string, StructNote> structNotes_;      // by LLVM struct name
    std::unordered_map<std::string, std::string> structAliases_;   // display name -> LLVM struct name
    std::vector<BlockFrame> blocks_;
};

} // namespace Omniscript