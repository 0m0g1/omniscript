#pragma once

#include <unordered_set>
#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Types/BaseType.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Expressions/Expression.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Driver/EngineConfigs.h>
#include <omniscript/Backends/LLVM/DebugInfo.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/FunctionExpression.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Expressions/ControlFlowExpressions.h>
#include <omniscript/Expressions/DeleteExpression.h>
#include <omniscript/Expressions/NewExpression.h>
#include <omniscript/Expressions/DeferExpression.h>
#include <omniscript/Expressions/TryExpression.h>
#include <omniscript/Expressions/FunctionInputExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>
#include <omniscript/Backends/LLVM/LLVMExternalFunctionResolver.h>

#include <llvm/IR/Module.h>
#include <llvm/IR/IRBuilder.h>
#include <llvm/IR/LLVMContext.h>
#include <llvm/Transforms/Scalar.h>
#include <llvm/Transforms/IPO.h>
#include <llvm/Support/DynamicLibrary.h>
#include <llvm/IR/GlobalVariable.h>
#include <llvm/IR/Constants.h>
#include <llvm/Target/TargetMachine.h>
#include <llvm/MC/TargetRegistry.h>
#include <llvm/Target/TargetOptions.h>
#include <llvm/TargetParser/Host.h>
#include <llvm/Support/raw_ostream.h>
#include <llvm/Support/FileSystem.h>
#include <llvm/IR/LegacyPassManager.h>
#include <llvm/Support/TargetSelect.h>
#include <llvm/Bitcode/BitcodeWriter.h>
#include <llvm/Config/llvm-config.h>

namespace Omniscript {
struct GlobalInit {
    llvm::GlobalVariable* variable;
    llvm::Value* value;
};

struct DynamicValue {
    enum Type { INT, FLOAT, STRING };
    Type type;
    union {
        int intValue;
        double floatValue;
    };
    std::string strValue;

    DynamicValue(int val) : type(INT), intValue(val) {}
    DynamicValue(int64_t val) : type(INT), intValue(static_cast<int>(val)) {}  
    DynamicValue(double val) : type(FLOAT), floatValue(val) {}
    DynamicValue(std::string val) : type(STRING), strValue(val) {}
};

using IRGenSymbolTableType = std::shared_ptr<SymbolTable<llvm::Value*, llvm::Type*>>;

class IRGenerator {
private:
    Config configs;
    IRGenSymbolTableType scope = std::make_shared<SymbolTable<llvm::Value*, llvm::Type*>>();
    IRGenSymbolTableType activeScope = scope;
    std::stack<llvm::BasicBlock*> insertionPointStack;
    std::vector<GlobalInit> globalInitializers;

    std::unique_ptr<llvm::LLVMContext> Context;
    std::unique_ptr<llvm::IRBuilder<>> Builder;
    std::unique_ptr<llvm::Module> Module;
    // -g: debug info builder. Declared after Context/Module so it is destroyed first. Null without -g.
    std::unique_ptr<DebugInfo> debugInfo_;
    std::unordered_map<std::string, DynamicValue*> runtimeVariables;
    std::unordered_map<std::string, std::unique_ptr<llvm::Module>> loadedModules;
    std::unordered_map<std::string, std::unique_ptr<llvm::Module>> generatedModules;

    llvm::Module* currentModule = nullptr;
    std::unordered_map<std::string, std::unordered_map<std::string, llvm::Value*>> modulePublicSymbols;
    std::vector<std::pair<llvm::GlobalVariable*, llvm::Value*>> globalInitList;

    // Updated resolver system
    std::unordered_map<std::string, std::unique_ptr<ExternalFunctionResolver>> resolvers;
    LinkDependencies linkerDependencies;

    llvm::Value* createBigIntAVX512(const std::string& str, unsigned bitSize);
    llvm::Value* createBigIntAVX2(const std::string& str, unsigned bitSize);
    llvm::Value* createBigIntAVX(const std::string& str, unsigned bitSize);
    llvm::Value* loadMemberFromStruct(llvm::Value* structPtr, llvm::StructType* structType, const std::string& memberName);
    llvm::Value* loadMemberFromClass(llvm::Value* classPtr, llvm::StructType* classType, const std::string& memberName);
    int getStructMemberIndex(llvm::StructType* structType, const std::string& memberName);
    inline std::string formatError(const std::string& msg) const {
        return "[IRGenerator] " + msg;
    }

    std::vector<std::shared_ptr<FunctionExpression>> userDefinedFunctions;

    // ---- Closures (v1: capture by reference, no heap) ----
    // Functions whose bodies are being generated right now (innermost last).
    std::vector<llvm::Function*> bodyStack_;
    // A nested function that uses variables of an enclosing function gets a hidden first parameter `ptr env`
    // (an array of pointers to the creator's allocas). Calls to it pass `env`; it must not escape its creator.
    struct ClosureInfo {
        llvm::AllocaInst* env = nullptr;      // env array, in the creator's entry block (null for a `move` closure)
        llvm::AllocaInst* envSlot = nullptr;  // `move` closure: entry-block slot holding the arena-allocated env pointer
        bool              isMove = false;     // env was copied into an arena: the closure may outlive its creator's frame
        llvm::Function*   creator = nullptr;  // function that owns the captured variables
        std::string       name;               // for diagnostics
        FileSpan          span;               // where the nested function is declared
    };
    std::unordered_map<llvm::Function*, ClosureInfo> closureInfo_;
    // Generates a nested function's body at its creation point; turns it into a closure if it captures.
    void generateNestedFunction(const std::shared_ptr<FunctionExpression>& func, SymbolTableType scope);
    void finishClosure(llvm::Function* lambda, const std::string& name, bool isMove = false, const std::string& moveArena = "");
    llvm::Value* closureEnvValue(const ClosureInfo& info);   // the env pointer to pass: the stack array, or the loaded arena pointer
    bool closureEnvIsStack(llvm::Value* pair, int depth = 0); // true if a {code, env} value may point into a stack frame
    void checkClosureEscapes(llvm::Function* creator);
    // closure(T) => R values: { code, env } (llvm struct "omni.closure")
    llvm::StructType* closureStructType();
    llvm::Function* getClosureThunk(llvm::Function* fn);   // (ptr env, params...) => fn(params...)
    llvm::Value* makeClosureValue(llvm::Function* fn);     // pair from a plain fn (thunk) or a capturing local function

    // Helper methods for external function resolution
    void initializeTargetFromConfig();
    void setupModuleMetadata();
    void setupOptimizationPipeline();
    void setupDebugInfo();
    void createEntryFunction();
    void setupExternalResolvers();

    mutable std::mutex features_mutex;

public:
    
    IRGenerator(const Config& configs);

    std::unique_ptr<llvm::Module> getModule() { return std::move(Module); }
    llvm::Module* getCurrentModule() { return currentModule; }
    std::unique_ptr<llvm::LLVMContext> getContext() { return std::move(Context); }
    llvm::IRBuilder<>* getBuilder() { return Builder.get(); }
    std::unique_ptr<llvm::TargetMachine> targetMachine;
    Config getConfig() const { return configs; }
    std::unique_ptr<llvm::Module> cloneModule();

    // Access to link dependencies for the backend
    const LinkDependencies& getLinkDependencies() const { return linkerDependencies; }
    LinkDependencies& getLinkDependencies() { return linkerDependencies; }

    // Helper methods for target configuration using TargetInfo
    std::string resolveCPUName(const std::string& triple);
    std::string buildFeatureString(const std::string& triple);
    TargetArch getTargetArchFromTriple(const TargetInfo::TargetTriple& triple);
    bool validateTargetTripleCompatibility(const std::string& triple, const std::string& cpu);
    
    bool supportsAVX512();
    bool supportsAVX2();

    void initialize();
    void addMainFunction();
    void finalize();
    // -g: repairs debug locations and finishes the DIBuilder. Call after addMainFunction, before verifyModule.
    void finalizeDebugInfo();

    void printIR();
    void printErrors();
    void printErrors(llvm::Module& module);
    void printAssembly(llvm::Module* module);

    std::string debugType(llvm::Type* type);
    void optimizeModule(int level = 3); 

    bool isLoadedModule(const std::string& modulePath);
    bool isLoadedModuleMember(const std::string& modulePath, const std::string& memberName);
    void activateModuleMembers(const std::vector<std::string>& members);
    void linkModules();

    inline void addExternalResolver(const std::string& language, std::unique_ptr<ExternalFunctionResolver> resolver) {
        resolvers[language] = std::move(resolver);
    }

    inline void pushActiveBlock() {
        llvm::BasicBlock* currentBlock = Builder->GetInsertBlock();
        insertionPointStack.push(currentBlock);
    }

    inline void popActiveBlock() {
        if (insertionPointStack.empty()) {
            return;
        }
        llvm::BasicBlock* prevBlock = insertionPointStack.top();
        insertionPointStack.pop();
        if (prevBlock) {
            Builder->SetInsertPoint(prevBlock);
        }
        
    }

    inline void pushScope(const std::string& name = "") {
        activeScope = activeScope->createChildScope(name);
    }
    
    inline void popScope() {
        if (activeScope->getParent()) {
            activeScope = activeScope->getParent();
        }
    }

    inline bool fileExists(const std::string& path) {
        return !path.empty() && llvm::sys::fs::exists(llvm::Twine(path));
    }

    void generateModule (
        const std::string& modulePath,
        const std::string& alias,
        const std::vector<std::shared_ptr<Statement>>& statements,
        const std::unordered_map<std::string, std::string>& importedAliases,
        bool importAll
    );

    void importModule(const std::string& moduleName, const std::vector<std::string>& members);
    static bool symbolExistsInDLL(const std::string& dllPath, const std::string& symbolName);
    static bool symbolExistsInStaticLib(const std::string& libPath, const std::string& symbolName);

    llvm::Value* codegen(
        std::shared_ptr<Expression> value,
        SymbolTableType scope
    );
    // The real code generator; codegen() wraps it to set the debug location (-g).
    llvm::Value* codegenImpl(
        std::shared_ptr<Expression> value,
        SymbolTableType scope
    );
    llvm::Value* codegenPrimitive(
        std::shared_ptr<Expression> value,
        SymbolTableType scope);
    llvm::Type* resolveLLVMType(std::shared_ptr<Type> type);
    
    llvm::Value* createNullValue(llvm::Type* type);
    llvm::Value* createNullPointer(llvm::Type* pointeeType);
    llvm::Value* createNullableValue(llvm::Value* opt);
    llvm::Value* createNullableValueOr(llvm::Value* opt, llvm::Value* fallback);
    llvm::Value* createRawPointer(uintptr_t address, llvm::Type* pointeeType);
    
    llvm::Value* create8BitInteger(int8_t value);
    llvm::Value* create16BitInteger(int16_t value);
    llvm::Value* create32BitInteger(int32_t value);
    llvm::Value* create64BitInteger(int64_t value);
    llvm::Value* createUnsigned8BitInteger(uint8_t value);
    llvm::Value* createUnsigned16BitInteger(uint16_t value);
    llvm::Value* createUnsigned32BitInteger(uint32_t value);
    llvm::Value* createUnsigned64BitInteger(uint64_t value);
    
    
    #ifdef __ARM_ARCH
        llvm::Value* create16BitFloat(__fp16 value);
    #elif defined(__x86_64__) || defined(__i386__)
        llvm::Value* create16BitFloat(_Float16 value);
    #endif
        
    llvm::Value* create32BitFloat(float value);
    llvm::Value* create64BitFloat(double value);
    llvm::Value* create80BitFloat(long double value);
    llvm::Value* create128BitFloat(__float128 value);
    
    llvm::Value* createBigInt(const std::string& str, unsigned bitWidth); 

    llvm::Value* createChar(char value);
    llvm::Value* createChar16(char16_t value);
    llvm::Value* createChar32(char32_t value);
    llvm::Value* createUTF8String(const std::string& str);
    llvm::Value* createUTF16String(const std::u16string& str);
    llvm::Value* createUTF32String(const std::u32string& str);
    
    llvm::Value* createBool(bool value);
    
    llvm::Function* getOrCreateGlobalInitFunction();
    void scheduleGlobalInitialization(
        const std::string& name,
        llvm::GlobalVariable* gVar,
        llvm::Value* initialValue
    );
    void finalizeGlobalInitializers();
    llvm::Value* assignVariable(
        std::shared_ptr<VariableAssignment> statement,
        SymbolTableType scope
    );
    llvm::Value* createConstant(const std::string& name, llvm::Type* type, llvm::Value* value);
    llvm::Value* reassign(const std::string& name, llvm::Value* newValue);
    llvm::Value* getAddressOf(const std::string& varname);
    llvm::Value* getReferenceToVariable(const std::string& varname);
    llvm::Value* getVariable(const std::string& varname, bool extractValue = false);
    
    llvm::Value* createDynamicVariable(const std::string& name, llvm::Value* value);
    llvm::Value* createDynamicConstant(const std::string& name, llvm::Value* value);
    llvm::Value* assignDynamicVariable(const std::string& name, llvm::Value* newValue);
    llvm::Value* getDynamicVariable(const std::string& name);
    llvm::Value* generateOpaqueDynamicVariable(const std::string& name, llvm::Value* value);

    llvm::Value* createFixedArray(llvm::Type* elementType, size_t arraySize, const std::vector<llvm::Value*>& elements);
    void createFixedArrayInPlace(
            llvm::Value* destination,
            llvm::ArrayType* arrayType,
            const std::vector<llvm::Value*>& elements
        );
    llvm::Function* createExternFunction(std::shared_ptr<FunctionExpression> func, SymbolTableType scope);
    llvm::Function* createIntrinsicFunction(
        const std::string& name,
        const std::string& intrinsicName,
        llvm::Type* returnType
    );
    llvm::Function* createFunction(
        const std::string& name,
        std::vector<std::shared_ptr<Expression>>& body,
        llvm::Type* returnType,
        std::vector<std::shared_ptr<Expression>>& params,
        SymbolTableType scope,
        bool isVarArg = false
    );
    void compileAllFunctionBodies(SymbolTableType scope);
    llvm::Function* registerFunction(
        const std::string& name,
        llvm::Type* returnType,
        std::vector<std::shared_ptr<Expression>>& params,
        SymbolTableType scope,
        bool isVarArg = false
    );
    void generateFunctionBody(
        const std::string& name,
        llvm::Function* function,
        std::vector<std::shared_ptr<Expression>>& params,
        std::vector<std::shared_ptr<Expression>>& funcBody,
        SymbolTableType scope
    );
    llvm::Value* createCall(
        const std::string& callee, 
        std::vector<llvm::Value*>& args, 
        llvm::BasicBlock* activeBlock = nullptr
    );
    llvm::Value* createCall(
        const std::string& callee, 
        std::vector<llvm::Value*>& args,
        const std::string& functionTypeName
    );
    bool currentBlockHasTerminator() const;

    // Innermost-last stack of enclosing loops: where `break` and `continue` jump to.
    struct LoopTarget {
        llvm::BasicBlock* breakTarget;
        llvm::BasicBlock* continueTarget;
        llvm::Function*   function;
        size_t            dtorDepth = 0;   // index of the loop body's destructor scope (see dtorScopes_)
    };
    std::vector<LoopTarget> loopTargets_;

    // ---- Destructors (`~destructor()`) ----
    // Struct locals are recorded per lexical scope (function body, loop body, if/else branch) and their
    // `<Struct>.destructor` is called in reverse order when the scope ends: normal fall-through,
    // `return` (all scopes of the current function), `break` / `continue` (scopes inside the loop).
    // Independent of pushScope()/popScope(), which only handle name lookup.
    // An entry is either a struct local to destroy (ptr + structName) or a `defer` action (ptr == nullptr,
    // deferred set): the action is re-emitted at every exit of the scope, in the same reverse order.
    struct DtorLocal {
        llvm::Value* ptr = nullptr;
        std::string structName;
        std::shared_ptr<Expression> deferred;   // `defer` action, emitted at scope exit
        SymbolTableType deferScope;             // symbol scope the action was written in
    };
    std::vector<std::vector<DtorLocal>> dtorScopes_;
    size_t dtorBase_ = 0;                       // first dtor scope of the function being compiled
    void registerDtorLocal(llvm::Value* alloca, llvm::Type* type);
    llvm::Function* findDestructor(const std::string& structName);        // `<Struct>.destructor`, tolerant of mangled suffixes
    void ensureOwningMembers(const std::string& structName);
    llvm::Function* findCopyConstructor(const std::string& structName);   // `<Struct>.constructor(this, o: <Struct>&)`
    // `let b = a;` / `b = a;`: copies a struct that has a destructor and a copy constructor, so each variable
    // owns its own resources. Temporaries are returned unchanged (they are moved).
    llvm::Value* copyOwnedStruct(llvm::Value* value, llvm::Type* type);
    // Value to store into a field or element: copies an owned struct, moves a temporary.
    llvm::Value* storeableStruct(llvm::Value* value, llvm::Type* type);
    void unregisterDtorLocal(llvm::Value* ptr);   // the value was moved elsewhere (member / element): its new owner destroys it
    void registerDefer(const std::shared_ptr<Expression>& action, SymbolTableType scope);   // `defer`
    void emitDtors(size_t fromDepth, llvm::Value* skip = nullptr);         // emit scopes top..fromDepth, does not pop them
    inline void beginDtorScope() { dtorScopes_.emplace_back(); }
    inline void endDtorScope() {                // block end: destroy, then drop the scope
        if (!dtorScopes_.empty()) {
            if (!currentBlockHasTerminator()) emitDtors(dtorScopes_.size() - 1);
            dtorScopes_.pop_back();
        }
    }
    llvm::Value* createLoopJump(bool isBreak, const FileSpan& span);

    // ---- try / throw (IRGenTry.cpp) ----
    // No unwinder. A throw copies its payload into the module's error buffer, stores the payload's type id and
    // sets the error flag, then leaves through the same exit path as `return` (destructors and defers run). Inside
    // a try in the same function it branches to that try's dispatch block; otherwise the function returns and
    // every caller checks the flag right after the call (emitErrorCheckAfterCall).
    struct TryTarget {
        llvm::Function*   function;
        llvm::BasicBlock* dispatch;
        size_t            dtorDepth;   // index of the try body's destructor scope (see dtorScopes_)
    };
    std::vector<TryTarget> tryTargets_;
    bool suppressErrorChecks_ = false;   // set while emitting cleanups on the error path
    llvm::GlobalVariable* errorGlobal(const char* name, llvm::Type* type);
    bool errorStateIsThreadLocal() const;   // true for native AOT builds (see errorGlobal)
    llvm::Value* createTry(const std::shared_ptr<TryExpression>& tryExpr, SymbolTableType scope);
    llvm::Value* createThrow(const std::shared_ptr<ThrowExpression>& throwExpr, SymbolTableType scope);
    void emitErrorExit(llvm::Value* skip = nullptr);   // flag is (or is about to be) set: run cleanups, go to handler or return
    void emitErrorCheckAfterCall(llvm::CallInst* call);
    llvm::Value* createNew(const std::shared_ptr<NewExpression>& nw, SymbolTableType scope);
    // `delete p;`: null-check, run `<Struct>.destructor` if the pointee has one, then free().
    llvm::Value* createDelete(const std::shared_ptr<DeleteExpression>& del, SymbolTableType scope);
    // `text ${expr}` -> snprintf into one of 8 rotating 512-byte scratch buffers; yields the char* buffer.
    llvm::Value* createStringTemplate(const std::shared_ptr<Expression>& expr, SymbolTableType scope);
    llvm::Value* createReturn(llvm::Value* returnValue, llvm::Type* expectedReturnType);

    bool isNullableStruct(llvm::Type* type);
    llvm::Value* createUnaryExpression(llvm::Value* operand, TokenTypes op, bool isPostfix);
    llvm::Value* createBinaryExpression(llvm::Value* left, TokenTypes op, llvm::Value* right, bool isUnsigned = false);
    llvm::Value* createTernaryExpression(llvm::Value* cond, llvm::Value* truthy, llvm::Value* falsey);

    llvm::Value* createObjectInstance(
        const std::string& objectType,
        const std::string& instanceName,
        const std::vector<llvm::Value*>& args = {},
        bool isGlobal = true
    );
    
    llvm::Value* loadMemberValue(
        const std::string& objectName, 
        const std::string& memberName
    );

    void setMemberValue(
        llvm::Value* object, 
        const std::string& memberName, 
        llvm::Value* newValue
    );

    // Set around createObjectInstance by the call codegen: the mangled name of the constructor the call was bound to.
    // createStructInstance prefers it, because `ptr` parameters of different overloads look identical in LLVM.
    std::string preferredCtorName_;

    void createStructType(const std::string& name, const std::vector<llvm::Type*>& fieldTypes);
    llvm::Value* createStructInstance(
        const std::string& structName,
        const std::string& varName,
        const std::vector<llvm::Value*>& args,
        bool isGlobal = true
    );
    
    llvm::Value* createEnum(
        const std::vector<std::string>& names,
        const std::vector<llvm::Value*>& values,
        const std::string& enumName,
        bool isGlobal
    );

    llvm::Value* createEnumWithLookup(
        const std::vector<std::string>& names,
        const std::vector<llvm::Value*>& values,
        const std::string& enumName,
        bool isGlobal
    );

    llvm::Value* createEnumClass(
        const std::vector<std::string>& names,
        const std::vector<llvm::Value*>& values,
        const std::string& className,
        bool isGlobal
    );

    llvm::Value* createEnumClassWithLookup(
        const std::vector<std::string>& names,
        const std::vector<llvm::Value*>& values,
        const std::string& className,
        bool isGlobal
    );

    llvm::Value* getEnumValue(const std::string& enumName, const std::string& memberName);

    llvm::Value* createIfStatement(
        const std::vector<std::shared_ptr<Expression>>& conditions,
        const std::vector<std::shared_ptr<Expression>>& bodies,
        const std::shared_ptr<Expression>& elseBody,
        SymbolTableType scope
    );
    llvm::Value* createForLoop(
        const std::shared_ptr<ForLoopExpression>& forExpr,
        SymbolTableType scope
    );
    llvm::Value* createWhileLoop(
        const std::shared_ptr<WhileLoopExpression>& whileExpr,
        SymbolTableType scope
    );
     
    llvm::Value* handleAccessExpression(std::shared_ptr<AccessExpression> expr, 
                                      SymbolTableType scope);
    
    
    llvm::Value* handleMemberAccess(std::shared_ptr<MemberAccessExpression> expr,
                                  llvm::Value* baseValue,
                                  SymbolTableType scope,
                                  bool preservePointer = false
                                );
    
    llvm::Value* handleArrowAccess(std::shared_ptr<ArrowAccessExpression> expr,
                                 llvm::Value* baseValue,
                                 SymbolTableType scope);
    
    llvm::Value* handleDereference(std::shared_ptr<DereferenceExpression> expr,
                                 llvm::Value* baseValue,
                                 SymbolTableType scope);
    
    llvm::Value* handleIndexAccess(std::shared_ptr<IndexAccessExpression> expr,
                                  llvm::Value* baseValue,
                                  SymbolTableType scope);
    llvm::Value* createModuleObject(
        const std::string& moduleName,
        const std::unordered_map<std::string, llvm::Value*>& members
    );
    // srcUnsigned: the source Omniscript type is unsigned, so integer widening zero-extends.
    // Values registered in unsignedValues (call args, return values) are treated the same way.
    llvm::Value* generateCast(llvm::Value* src, llvm::Type* destType, bool srcUnsigned = false);
    std::unordered_set<const llvm::Value*> unsignedValues;
};

} // namespace omniscript