// IRGenAssignmentsAndGetters.cpp
#include <omniscript/Backends/LLVM/IRGenerator.h>
#include <omniscript/Semantic/VariableAttributes.h>
#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Expressions/Expressions.h>
#include <omniscript/Backends/LLVM/ExternalFunctionResolvers/WindowsAPILLVMResolver.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Expressions/CallableExpression.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Types/DerivedTypes.h>
#include <string>
#include <cstdio>
#include <typeinfo>
#include <cstdlib>
#include <unordered_map>
#include <unordered_set>

namespace Omniscript {

// Storage (alloca / global) of variables declared `volatile`. Every later load and store of such a
// variable is emitted volatile too, so the optimizer cannot remove, merge or reorder them.
static std::unordered_set<const llvm::Value*> volatileStorage;

// Storage (alloca / global) of variables declared with an unsigned type. getVariable marks every
// value loaded from such storage in `unsignedValues`, so generateCast zero-extends it (BUG-001).
static std::unordered_set<const llvm::Value*> unsignedStorage;

// Lets other IR files (parameter allocas in IRGenFunctions.cpp) mark their storage as unsigned.
void markUnsignedStorage(const llvm::Value* storage) { unsignedStorage.insert(storage); }

// generateCast is signless and always sign-extends. A u8/u16/u32 value widened into a wider
// variable (`let x: int = A[0]`) must zero-extend or bytes >= 0x80 turn negative.
static bool isUnsignedKind(const std::shared_ptr<Type>& t) {
    if (!t) return false;
    switch (t->getKind()) {
        case Kind::UInt8: case Kind::UInt16: case Kind::UInt32: case Kind::UInt64:
        case Kind::Size_t:
            return true;
        default:
            return false;
    }
}

// What the LLVM type alone loses (signedness, bool/char, the Omniscript name), for the debug info (-g).
DebugTypeHint makeDebugTypeHint(const std::shared_ptr<Type>& type) {
    DebugTypeHint hint;
    if (!type) return hint;
    hint.name = type->getName();
    // Opaque LLVM pointers lose the pointee: spell it "T*" so the debug info can type the pointer (char*, Node*, ...).
    if (type->isPointer() || type->isReference()) {
        if (auto pointee = type->getPointeeType()) {
            const std::string inner = pointee->getName();
            if (!inner.empty()) hint.name = inner + "*";
        }
    }
    hint.isUnsigned = isUnsignedKind(type);
    hint.isBool = type->isBool();
    hint.isChar = type->isChar();
    return hint;
}

// Looks through arithmetic: `BASE + 1` with BASE: u32 is unsigned even if the node itself is typed i32.
static bool isUnsignedSource(const std::shared_ptr<Expression>& e) {
    if (!e) return false;
    if (isUnsignedKind(e->getType())) return true;
    if (auto b = std::dynamic_pointer_cast<BinaryExpression>(e)) {
        switch (b->op.getType()) {
            case TokenTypes::Plus: case TokenTypes::Minus: case TokenTypes::Multiply:
            case TokenTypes::Divide: case TokenTypes::Modulo:
                return isUnsignedSource(b->left) || isUnsignedSource(b->right);
            default:
                return false;
        }
    }
    return false;
}

// Where each global was first declared ("file:line"), for the duplicate-declaration error.
static std::unordered_map<const llvm::GlobalVariable*, std::string> globalDeclSites;

llvm::Value* IRGenerator::assignVariable(
    std::shared_ptr<VariableAssignment> statement,
    SymbolTableType scope
) {
    // The LLVM function type createCall needs for an indirect call through variable "<name>". A closure variable is
    // stored as the { code, env } pair, so resolveLLVMType gives the pair struct; the call needs the plain signature.
    auto callTypeForFunctionVariable = [this](const std::shared_ptr<Type>& t, llvm::Type* resolved) -> llvm::Type* {
        auto fn = std::dynamic_pointer_cast<FunctionType>(t);
        if (!fn || !fn->isClosure) return resolved;
        llvm::Type* retTy = resolveLLVMType(fn->returnType);
        if (!retTy) return resolved;
        std::vector<llvm::Type*> pty;
        for (const auto& p : fn->parameterTypes) {
            llvm::Type* pt = resolveLLVMType(p);
            if (!pt) return resolved;
            pty.push_back(pt);
        }
        return llvm::FunctionType::get(retTy, pty, fn->isVarArg);
    };
    std::string name = statement->variableName;
    DEBUG_LOG("assignVariable '" + name + "': node type is '" +
              (statement->getType() ? statement->getType()->toString() : std::string("<none>")) + "'");
    llvm::Type* type = resolveLLVMType(statement->getType());
    DEBUG_LOG("Variable '" + name + "' has type '" + debugType(type) + "'");
    
    // A function-typed variable stores a pointer to the function. The bare FunctionType is
    // unsized and cannot be allocated or used as a global's value type.
    if (type && type->isFunctionTy()) {
        type = Builder->getPtrTy();
    }

    if (type && type == closureStructType() && statement->isGlobal) {
        console.reportError(Console::SEMANTIC_ERROR,
            "Global '" + name + "' cannot hold a closure: a closure points at its creator's stack frame and cannot escape it",
            statement->getSpan().start.line > 0 ? statement->getSpan() : FileSpan{});
        return nullptr;
    }

    bool isGlobal = statement->isGlobal;
    bool isConstant = statement->isConstant;
    bool isVolatile = statement->isVolatile;
    llvm::GlobalValue::LinkageTypes linkage = llvm::GlobalValue::InternalLinkage;
    llvm::Module* activeModule = currentModule;

    if (statement->getType()->isFunction()) {
        activeScope->addType("*" + name, callTypeForFunctionVariable(statement->getType(), resolveLLVMType(statement->getType())));
    }

    // --- Handle external variables ---
    if (statement->isExtern) {
        std::string externName = statement->externName.empty() ? name : statement->externName;
        std::string genericStatic = statement->genericStatic;
        std::string genericDynamic = statement->genericDynamic;
        
        // Resolve platform-specific library paths
        auto targetOS = configs.resolveTargetOS();
        switch (targetOS) {
            case TargetOS::Windows:
                if (!statement->windowsStatic.empty()) genericStatic = statement->windowsStatic;
                if (!statement->windowsDynamic.empty()) genericDynamic = statement->windowsDynamic;
                break;
            case TargetOS::Linux:
            case TargetOS::FreeBSD:
            case TargetOS::Android:
                if (!statement->linuxStatic.empty()) genericStatic = statement->linuxStatic;
                if (!statement->linuxShared.empty()) genericDynamic = statement->linuxShared;
                break;
            case TargetOS::MacOS:
            case TargetOS::iOS:
                if (!statement->macosStatic.empty()) genericStatic = statement->macosStatic;
                if (!statement->macosShared.empty()) genericDynamic = statement->macosShared;
                break;
            default: break;
        }

        // Check symbol existence in libraries
        bool staticExists = false;
        bool dynamicExists = false;
        
        if (!genericStatic.empty() && configs.mode != CompileMode::JIT) {
            if (WindowsAPIResolver::isWindowsSystemLibrary(genericStatic)) {
                staticExists = true; // Trust that Windows system libs have the symbol
            } else if (fileExists(genericStatic)) {
                staticExists = symbolExistsInStaticLib(genericStatic, externName);
                if (!staticExists) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify symbol '%s' exists in static library '%s'\n"
                        "2. Check library documentation for symbol availability\n"
                        "3. Ensure correct library is linked",
                        externName.c_str(), genericStatic.c_str()
                    );
                    console.reportError(
                        Console::RUNTIME_ERROR,
                        Console::formatString("Symbol '%s' not found in static library: '%s'",
                                         externName.c_str(), genericStatic.c_str()),
                        suggestion,
                        statement->getSpan()
                    );
                }
            }
        }

        if (!genericDynamic.empty() && !staticExists) {
            if (fileExists(genericDynamic)) {
                dynamicExists = symbolExistsInDLL(genericDynamic, externName);
                if (!dynamicExists) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify symbol '%s' exists in dynamic library '%s'\n"
                        "2. Check library documentation for symbol availability\n"
                        "3. Ensure correct library is linked",
                        externName.c_str(), genericDynamic.c_str()
                    );
                    console.reportError(
                        Console::RUNTIME_ERROR,
                        Console::formatString("Symbol '%s' not found in dynamic library: '%s'",
                                         externName.c_str(), genericDynamic.c_str()),
                        suggestion,
                        statement->getSpan()
                    );
                }
            }
            std::string error;
            auto dynLib = llvm::sys::DynamicLibrary::getPermanentLibrary(genericDynamic.c_str(), &error);
            if (!dynLib.isValid()) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify dynamic library '%s' exists and is accessible\n"
                    "2. Check file permissions\n"
                    "3. Ensure correct library path is specified",
                    genericDynamic.c_str()
                );
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Failed to load dynamic library '%s': %s",
                                     genericDynamic.c_str(), error.c_str()),
                    suggestion,
                    statement->getSpan()
                );
            }
        }

                // A linkage-only extern (`extern "C" let stdout: void*`) has no library
        // paths — it resolves from the process image (msvcrt.dll on Windows).
        // Skip the "not found" check; LLVM will link the ExternalLinkage global
        // to whatever the loaded process exposes.
        bool isLinkageOnly = genericStatic.empty() && genericDynamic.empty();

        if (!staticExists && !dynamicExists && !isLinkageOnly) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Verify external variable '%s' is defined in specified libraries\n"
                "2. Check static library '%s' or dynamic library '%s'\n"
                "3. Ensure correct library paths are provided",
                externName.c_str(), genericStatic.c_str(), genericDynamic.c_str()
            );
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("External variable '%s' not found in any specified libraries",
                                 externName.c_str()),
                suggestion,
                statement->getSpan()
            );
            return nullptr;
        }

        // Create external global variable — works for linkage-only too.
        llvm::GlobalVariable* externVar = new llvm::GlobalVariable(
            *activeModule, type, isConstant,
            llvm::GlobalValue::ExternalLinkage, nullptr, externName);

        // Add linker dependencies only if we have an actual library.
        if (staticExists || dynamicExists) {
            LinkDependencies::LibraryInfo info;
            if (staticExists) {
                info.name = genericStatic;
                info.path = genericStatic;
            } else {
                info.name = genericDynamic;
                info.path = genericDynamic;
            }
            linkerDependencies.addRequiredLibrary(info.name, info);
        }

        activeScope->set(name, externVar);
        DEBUG_LOG("Declared external variable '" + name + "' (extern name: '" + externName + "')");
        return externVar;
    }

    // A global may only be declared once: reusing its storage ignores the new type and size.
    if (isGlobal && !statement->isReassignment && !statement->isExtern) {
        if (auto* previous = llvm::dyn_cast_or_null<llvm::GlobalVariable>(activeScope->get(name))) {
            std::string message = "Global '" + name + "' is already declared";
            auto site = globalDeclSites.find(previous);
            if (site != globalDeclSites.end()) message += " (first declared at " + site->second + ")";
            console.reportError(
                Console::TYPE_ERROR,
                message,
                "Rename one of the declarations (included files and modules can currently collide too)",
                statement->getSpan());
            return nullptr;
        }
    }

    // --- If variable exists, reassign value ---
    // A local `let` is a new declaration even when the name is already visible (a sibling block's variable
    // or one from an enclosing scope): it gets its own alloca, so `let dv: double` never reuses the slot of
    // an earlier `let dv: JsonValue*`. Globals keep the old behaviour (a name is declared once).
    const bool declaresNewLocal = !statement->isReassignment && !isGlobal;
    if (activeScope->exists(name) && !declaresNewLocal) {
        llvm::Value* existingVar = activeScope->get(name);
        DEBUG_LOG("Variable '" + name + "' already exists. Reassigning value...");
        // `c = g;` on a closure local: the front end types the reassignment by the assigned function, but the slot
        // holds a { code, env } pair, so the value must be converted to a pair, not stored as a bare code pointer.
        if (auto* existingAlloca = llvm::dyn_cast_or_null<llvm::AllocaInst>(existingVar);
            existingAlloca && existingAlloca->getAllocatedType() == closureStructType()) {
            type = closureStructType();
        }

        if (statement->getValue() && !isConstant) {
            llvm::Value* newValue = codegen(statement->getValue(), scope);
            if (!newValue) return nullptr; // error already reported
            // closure(T) => R variable: a function name becomes { code, env }
            if (type == closureStructType()) {
                if (auto* fn = llvm::dyn_cast<llvm::Function>(newValue)) {
                    newValue = makeClosureValue(fn);
                    if (!newValue) return nullptr;
                }
            }
            if (newValue->getType() != type && !llvm::isa<llvm::AllocaInst>(newValue)) {
                newValue = generateCast(newValue, type, isUnsignedSource(statement->getValue()));
                if (!newValue) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify value type is compatible with variable '%s' type '%s'\n"
                        "2. Check expression type\n"
                        "3. Ensure proper type casting",
                        name.c_str(), debugType(type).c_str()
                    );
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("Failed to cast value when reassigning '%s'",
                                         name.c_str()),
                        suggestion,
                        statement->getSpan()
                    );
                    return nullptr;
                }
            }
            if (llvm::isa<llvm::AllocaInst>(newValue) && newValue->getType()->isPointerTy() &&
                type && !type->isPointerTy()) {
                // aggregates evaluate to their address; copy the value
                newValue = Builder->CreateLoad(type, newValue);
            }
            if (auto* st = llvm::dyn_cast_or_null<llvm::StructType>(type);
                statement->isReassignment && st && st->hasName() && findCopyConstructor(st->getName().str())) {
                if (llvm::Function* dtor = findDestructor(st->getName().str())) {
                    llvm::Value* source = nullptr;
                    if (auto* load = llvm::dyn_cast<llvm::LoadInst>(newValue)) source = load->getPointerOperand();
                    const bool temporary = source && (source->getName().starts_with("__anonymous_") ||
                                                      source->getName().starts_with("__ctor_tmp_"));
                    newValue = copyOwnedStruct(newValue, type);
                    Builder->CreateCall(dtor, { existingVar });
                    if (temporary) unregisterDtorLocal(source);   // moved into the variable
                }
            }
            llvm::StoreInst* store = Builder->CreateStore(newValue, existingVar, isVolatile || volatileStorage.count(existingVar) > 0);
            store->setAlignment(activeModule->getDataLayout().getPrefTypeAlign(newValue->getType()));
        }

        return existingVar;
    }

    // --- Struct field defaults for `let r: R;` ---
    // A declaration with no initializer used to be zero-filled, which silently dropped every declared field
    // default (`struct R { result: char* = ""; }` left `result` NULL, while `let r = R();` gave it ""). A struct
    // without a constructor is now initialised with the same default values `R()` produces.
    // Classes and structs with a constructor keep their existing behaviour.
    // The front end turns `let r: R;` into `let r: R = <null of type R>`, so the "no initializer" case arrives
    // with a NullExpression value rather than none. Treat that as no initializer, otherwise the defaults below
    // never apply to a parsed declaration (and the null constant is stored over them afterwards).
    const bool implicitNullInit = statement->getValue() &&
        std::dynamic_pointer_cast<NullExpression>(statement->getValue()) != nullptr;
    // A named struct type with no constructor and that is not a class: the case where field defaults are the
    // whole initialisation.
    auto isPlainStruct = [&]() -> bool {
        auto* st = type ? llvm::dyn_cast<llvm::StructType>(type) : nullptr;
        if (!st || !st->hasName() || st->isOpaque() || st->getNumElements() == 0) { if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] %s\n", "exit1: not a named struct type"); return false; }   // unnamed = Nullable<T>
        auto omni = statement->getType();
        if (!omni || omni->isPointer() || omni->isNullable()) { if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] %s\n", "exit2: type null/pointer/nullable"); return false; }
        auto udt = std::dynamic_pointer_cast<UserDefinedType>(omni);
        if (!udt) { if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] %s\n", "exit3: not UserDefinedType: %s", omni->toString().c_str()); return false; }
        // This used to test `omni->getKind() != Kind::Struct`. A user type does not necessarily report
        // Kind::Struct (the trace showed defaultsApply=0 for a plain `struct R` with no constructor), so classes
        // are excluded by symbol instead, trying the same spellings as the front end (alias-qualified, bare).
        std::vector<std::string> names{udt->name};
        const size_t dot = udt->name.rfind('.');
        if (dot != std::string::npos) names.push_back(udt->name.substr(dot + 1));
        // Classes and structs with constructors now get their field defaults too (K04, I01, K07, Y07).
        // A type whose constructors all need arguments is left alone (`let c: C;` cannot call them, and
        // building the default call would report an arity error): require a zero-argument constructor
        // (LLVM function `<T>.constructor*` taking only `this`) whenever any constructor exists.
        for (const auto& n : names) {
            if (scope->getOverloads(n + ".constructor").empty()) continue;
            bool zeroArgCtor = false;
            bool anyCtorEmitted = false;
            if (activeModule) {
                for (llvm::Function& f : activeModule->functions()) {
                    if (!f.getName().starts_with(n + ".constructor")) continue;
                    anyCtorEmitted = true;
                    if (f.arg_size() == 1) { zeroArgCtor = true; break; }
                }
            }
            // Constructors are not emitted yet when `main` is generated before the class body: then the parser-
            // inserted empty constructor is assumed (hypothesis (a) for K04/K07/I01/Y07).
            if (!anyCtorEmitted) zeroArgCtor = true;
            if (std::getenv("OS_TRACE_DEFAULTS"))
                fprintf(stderr, "[defaults] type=%s emitted=%d zeroArg=%d elems=%u\n", n.c_str(), (int)anyCtorEmitted, (int)zeroArgCtor, st->getNumElements());
            if (!zeroArgCtor) return false;
            if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] %s\n", "ctor ok for %s", n.c_str());
        }
        return true;
    };
    auto structDefaultsApply = [&]() -> bool {
        if ((statement->getValue() && !implicitNullInit) || statement->isExtern || statement->isReassignment) {
            if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] exit0: var=%s value=%s nullInit=%d type=%s\n", statement->variableName.c_str(), statement->getValue() ? typeid(*statement->getValue()).name() : "none", (int)implicitNullInit, statement->getType() ? statement->getType()->toString().c_str() : "?");
            return false;
        }
        return isPlainStruct();
    };
    // The default value of every field, in field order (the same list `R()` is built from). Returns false when
    // it cannot be computed or when every default is null/zero (the zero fill is already right then).
    auto collectStructDefaults = [&](std::vector<llvm::Value*>& out) -> bool {
        out.clear();
        auto* st = llvm::cast<llvm::StructType>(type);
        auto udt = std::dynamic_pointer_cast<UserDefinedType>(statement->getType());
        std::vector<std::shared_ptr<Statement>> noArgs;
        // Generated call: give it the declaration's position so an error from it points at the `let`.
        auto generatedCall = std::make_shared<Call>(udt->name, noArgs);
        generatedCall->setSpan(statement->getSpan());
        auto callExpr = std::dynamic_pointer_cast<CallExpression>(generatedCall->express(scope));
        if (std::getenv("OS_TRACE_DEFAULTS"))
            fprintf(stderr, "[defaults] call=%d members=%zu elems=%u\n", callExpr ? 1 : 0, callExpr ? callExpr->members.size() : (size_t)0, st->getNumElements());
        if (!callExpr || callExpr->members.size() != st->getNumElements()) return false;
        for (const auto& m : callExpr->members) {
            if (!m || !m->value) return false;
            llvm::Value* v = codegen(m->value, scope);
            if (!v) return false;
            out.push_back(v);
        }
        bool anyNonZero = false;
        for (llvm::Value* v : out) {
            auto* c = llvm::dyn_cast<llvm::Constant>(v);
            if (!c || !c->isNullValue()) anyNonZero = true;
        }
        return anyNonZero;
    };
    // Converts a default value to the field's LLVM type the way createStructInstance does for field initialisers.
    auto fitToField = [&](llvm::Value* v, llvm::Type* expected) -> llvm::Value* {
        if (v->getType()->isPointerTy() && !expected->isPointerTy()) {
            v = Builder->CreateLoad(expected, v);   // aggregates evaluate to their address
        }
        if (v->getType() != expected) {
            llvm::Type* from = v->getType();
            if (from->isFloatingPointTy() && expected->isFloatingPointTy()) v = Builder->CreateFPCast(v, expected);
            else if (from->isIntegerTy() && expected->isIntegerTy()) v = Builder->CreateIntCast(v, expected, from->getIntegerBitWidth() != 1);
            else if (from->isIntegerTy() && expected->isFloatingPointTy()) v = Builder->CreateSIToFP(v, expected);
            else if (from->isFloatingPointTy() && expected->isIntegerTy()) v = Builder->CreateFPToSI(v, expected);
        }
        return v->getType() == expected ? v : nullptr;
    };

    // --- GLOBAL VARIABLE HANDLING ---
    if (isGlobal) {
        llvm::Constant* initVal = llvm::Constant::getNullValue(type);

        llvm::GlobalVariable* gVar = new llvm::GlobalVariable(
            *activeModule,
            type,
            isConstant,
            linkage,
            initVal,
            name
        );
        const auto declSpan = statement->getSpan();
        globalDeclSites[gVar] = std::string(declSpan.start.filePath) + ":" + std::to_string(declSpan.start.line);
        if (debugInfo_) debugInfo_->declareGlobal(gVar, name, makeDebugTypeHint(statement->getType()), declSpan);
        if (isVolatile) volatileStorage.insert(gVar);
        if (isUnsignedKind(statement->getType())) unsignedStorage.insert(gVar);
        if (const unsigned wanted = variableAlignment(statement->variableName)) {
            gVar->setAlignment(llvm::Align(wanted));   // `let x: T align(N)`
        }

        // No initializer: apply the struct's field defaults (constant initializer when every default is a
        // constant, otherwise stores in the global-init function, like a non-constant initializer below).
        const bool globalDefaultsApplied = structDefaultsApply();
        if (globalDefaultsApplied) {
            llvm::Function* initFunc = getOrCreateGlobalInitFunction();
            llvm::BasicBlock* curBlock = Builder->GetInsertBlock();
            const bool inInit = curBlock && curBlock->getParent() == initFunc;
            llvm::IRBuilder<>::InsertPoint savedIP;
            if (!inInit) {
                savedIP = Builder->saveIP();
                llvm::BasicBlock& entryBlock = initFunc->getEntryBlock();
                Builder->SetInsertPoint(&entryBlock, entryBlock.begin());
            }
            std::unordered_map<std::string, std::string>& classBaseNames();
            auto* declSt = llvm::cast<llvm::StructType>(type);
            const bool derivedClass = classBaseNames().count(declSt->getName().str()) > 0;
            std::vector<llvm::Value*> defaults;
            if (collectStructDefaults(defaults)) {
                auto* st = llvm::cast<llvm::StructType>(type);
                bool allConst = !derivedClass;   // element 0 (`__base`) has only a null placeholder
                std::vector<llvm::Constant*> consts;
                for (unsigned i = 0; allConst && i < defaults.size(); ++i) {
                    auto* c = llvm::dyn_cast<llvm::Constant>(defaults[i]);
                    if (!c || c->getType() != st->getElementType(i)) { allConst = false; break; }
                    consts.push_back(c);
                }
                if (allConst) {
                    gVar->setInitializer(llvm::ConstantStruct::get(st, consts));
                } else {
                    for (unsigned i = 0; i < defaults.size(); ++i) {
                        if (i == 0 && derivedClass) continue;
                        llvm::Value* v = fitToField(defaults[i], st->getElementType(i));
                        if (!v) continue;   // incompatible default: leave this field zero
                        Builder->CreateStore(v, Builder->CreateStructGEP(st, gVar, i));
                    }
                }
            }
            // A derived class: its zero-argument constructor initialises the embedded base (same as the local case).
            if (derivedClass && implicitNullInit) {
                const std::string ctorPrefix = declSt->getName().str() + ".constructor";
                for (llvm::Function& f : activeModule->functions()) {
                    if (f.getName().starts_with(ctorPrefix) && f.arg_size() == 1) { Builder->CreateCall(&f, { gVar }); break; }
                }
            }
            if (!inInit) Builder->restoreIP(savedIP);
        }

        // `let g: R = R();` / `R(args)` on a plain struct: the call's members are the field values (the declared
        // defaults for the ones not given). Lowering the call itself creates the instance inside the current
        // function (an alloca) and loads it into the global, which left the global zero when another function read it.
        // Use the member values as the global's initializer instead.
        bool explicitStructHandled = false;
        if (!globalDefaultsApplied && !implicitNullInit && !statement->isExtern && !statement->isReassignment) {
            auto ce = std::dynamic_pointer_cast<CallExpression>(statement->getValue());
            auto* st = type ? llvm::dyn_cast<llvm::StructType>(type) : nullptr;
            if (ce && st && st->hasName() && !st->isOpaque() &&
                ce->members.size() == st->getNumElements() && isPlainStruct()) {
                llvm::Function* initFunc = getOrCreateGlobalInitFunction();
                llvm::BasicBlock* curBlock = Builder->GetInsertBlock();
                const bool inInit = curBlock && curBlock->getParent() == initFunc;
                llvm::IRBuilder<>::InsertPoint savedIP;
                if (!inInit) {
                    savedIP = Builder->saveIP();
                    llvm::BasicBlock& entryBlock = initFunc->getEntryBlock();
                    Builder->SetInsertPoint(&entryBlock, entryBlock.begin());
                }
                std::vector<llvm::Value*> vals;
                bool ok = true;
                for (const auto& m : ce->members) {
                    if (!m || !m->value) { ok = false; break; }
                    llvm::Value* v = codegen(m->value, scope);
                    if (!v) { ok = false; break; }
                    vals.push_back(v);
                }
                if (ok) {
                    bool allConst = true;
                    std::vector<llvm::Constant*> consts;
                    for (unsigned i = 0; i < vals.size(); ++i) {
                        auto* c = llvm::dyn_cast<llvm::Constant>(vals[i]);
                        if (!c || c->getType() != st->getElementType(i)) { allConst = false; break; }
                        consts.push_back(c);
                    }
                    if (allConst) {
                        gVar->setInitializer(llvm::ConstantStruct::get(st, consts));
                    } else {
                        for (unsigned i = 0; i < vals.size(); ++i) {
                            llvm::Value* v = fitToField(vals[i], st->getElementType(i));
                            if (!v) continue;
                            Builder->CreateStore(v, Builder->CreateStructGEP(st, gVar, i));
                        }
                    }
                    explicitStructHandled = true;
                }
                if (!inInit) Builder->restoreIP(savedIP);
            }
        }

        // If value is specified and not a constant, add runtime initializer. An implicit `= null` on a struct
        // whose defaults were applied above must not overwrite them with the zero constant, and an explicit
        // struct call handled above is already initialised.
        if (statement->getValue() && !(globalDefaultsApplied && implicitNullInit) && !explicitStructHandled) {
            if (type->isArrayTy()) {
                if (auto arrayLit = std::dynamic_pointer_cast<FixedArrayExpression>(statement->getValue())) {
                    llvm::ArrayType* arrayType = llvm::cast<llvm::ArrayType>(type);
                    std::vector<llvm::Constant*> elements;

                    for (const auto& elem : arrayLit->elements) {
                        auto* val = llvm::dyn_cast_or_null<llvm::Constant>(codegen(elem, scope));
                        if (!val) {
                            if (auto* bb = Builder->GetInsertBlock()) {
                                DEBUG_LOG("getVariable miss '" + name + "' in " + bb->getParent()->getName().str());
                                console.reportError(Console::RUNTIME_ERROR,
                                    "Lookup of '" + name + "' failed inside function '" + bb->getParent()->getName().str() + "'", FileSpan{});
                            }
                            std::string suggestion = Console::formatString(
                                "To resolve this:\n"
                                "1. Ensure array elements for '%s' are constant expressions\n"
                                "2. Check array initialization syntax\n"
                                "3. Verify element types",
                                name.c_str()
                            );
                            console.reportError(
                                Console::TYPE_ERROR,
                                Console::formatString("Global array '%s' has non-constant initializer element",
                                                 name.c_str()),
                                suggestion,
                                statement->getSpan()
                            );
                            return nullptr;
                        }
                        elements.push_back(val);
                    }

                    llvm::Constant* arrayInit = llvm::ConstantArray::get(arrayType, elements);
                    gVar->setInitializer(arrayInit);
                    activeScope->set(name, gVar);
                    return gVar;
                }
            } else {
                auto val = codegen(statement->getValue(), scope);
                if (!val) return nullptr; // error already reported
                // A constant initializer must have exactly the global's type (`let PI: float = 3.14;`
                // produces a double constant). Convert scalar constants here; the builder has no insert
                // point at module level, so generateCast cannot be used.
                if (val->getType() != type) {
                    if (auto* cf = llvm::dyn_cast<llvm::ConstantFP>(val)) {
                        if (type->isFloatingPointTy() && (cf->getType()->isFloatTy() || cf->getType()->isDoubleTy())) {
                            val = llvm::ConstantFP::get(type, cf->getValueAPF().convertToDouble());
                        }
                    } else if (auto* ci = llvm::dyn_cast<llvm::ConstantInt>(val)) {
                        if (type->isIntegerTy()) {
                            val = llvm::ConstantInt::get(llvm::cast<llvm::IntegerType>(type), ci->getSExtValue(), true);
                        } else if (type->isFloatingPointTy() && (type->isFloatTy() || type->isDoubleTy())) {
                            val = llvm::ConstantFP::get(type, static_cast<double>(ci->getSExtValue()));
                        }
                    }
                }
                auto* constVal = llvm::dyn_cast<llvm::Constant>(val);
                // An aggregate built from constants (`let window = { width: 800, height: 600 }`) evaluates
                // to the address of a temporary global that already holds the constant. Take its
                // initializer directly so the value does not depend on __top_level__ running first.
                if (!(constVal && constVal->getType() == type) && val->getType()->isPointerTy()) {
                    if (auto* srcGlobal = llvm::dyn_cast<llvm::GlobalVariable>(val)) {
                        if (srcGlobal->hasInitializer() && srcGlobal->getValueType() == type) {
                            constVal = srcGlobal->getInitializer();
                        }
                    }
                }
                if (constVal && constVal->getType() == type) {
                    gVar->setInitializer(constVal);
                } else {
                    llvm::Function* initFunc = getOrCreateGlobalInitFunction();
                    llvm::BasicBlock* curBlock = Builder->GetInsertBlock();
                    bool inInit = curBlock && curBlock->getParent() == initFunc;
                    DEBUG_LOG("[global-init] '" + name + "': val=" + debugType(val->getType()) +
                              ", isInstruction=" + std::string(llvm::isa<llvm::Instruction>(val) ? "yes" : "no") +
                              ", valFn=" + std::string(llvm::isa<llvm::Instruction>(val)
                                  ? llvm::cast<llvm::Instruction>(val)->getFunction()->getName().str() : "-") +
                              ", insertFn=" + std::string(curBlock ? curBlock->getParent()->getName().str() : "<none>") +
                              ", inInit=" + std::string(inInit ? "yes" : "no"));

                    llvm::IRBuilder<>::InsertPoint savedIP;
                    if (!inInit) {
                        savedIP = Builder->saveIP();
                        llvm::BasicBlock& entryBlock = initFunc->getEntryBlock();
                        Builder->SetInsertPoint(&entryBlock, entryBlock.begin());
                    }

                    // Aggregates evaluate to their address: copy the value into the global.
                    if (val->getType() != type && val->getType()->isPointerTy() && !type->isPointerTy()) {
                        val = Builder->CreateLoad(type, val);
                    }

                    // Non-constant scalar initializer (e.g. `BASE + 4` is a runtime add in the init
                    // function): the builder has an insert point here, so widen/convert it like a local.
                    if (val->getType() != type && !val->getType()->isPointerTy() && !type->isPointerTy() &&
                        !val->getType()->isAggregateType() && !type->isAggregateType()) {
                        if (auto* cast = generateCast(val, type, isUnsignedSource(statement->getValue()))) {
                            val = cast;
                        }
                    }

                    if (val->getType() != type) {
                        console.reportError(
                            Console::TYPE_ERROR,
                            Console::formatString("Initializer for global '%s' has type '%s' but the variable has type '%s'",
                                                  name.c_str(), debugType(val->getType()).c_str(), debugType(type).c_str()),
                            "Check the initializer's type against the declared type",
                            statement->getSpan());
                        if (!inInit) Builder->restoreIP(savedIP);
                        return nullptr;
                    }

                    // A runtime-initialised global is written once by the init function, so it cannot be
                    // marked LLVM-constant: a store to a constant global is UB and the optimiser folds
                    // loads to the zero initialiser (`const TWICE = BASE * 2` read as 0).
                    gVar->setConstant(false);
                    Builder->CreateStore(val, gVar);
                    if (!inInit) Builder->restoreIP(savedIP);
                }
            }
        }

        // A top-level object (not a function's `static`) is destroyed when the program ends.
        if (!statement->isStatic && type->isStructTy()) {
            std::vector<llvm::GlobalVariable*>& globalDtorList();
            globalDtorList().push_back(gVar);
        }

        activeScope->set(name, gVar);
        return gVar;
    }

    // --- LOCAL VARIABLE HANDLING ---
    if (!Builder->GetInsertBlock() || !Builder->GetInsertBlock()->getParent()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Cannot declare local variable '%s' outside a function body",
                             name.c_str()),
            "Declare it inside a function or mark it global",
            statement->getSpan()
        );
        return nullptr;
    }
    llvm::Function* function = Builder->GetInsertBlock()->getParent();
    llvm::BasicBlock* entryBlock = &function->getEntryBlock();

    if (!type || !type->isSized()) {
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot allocate local variable '%s': type '%s' is null or unsized",
                                  name.c_str(), type ? debugType(type).c_str() : "<null>"),
            "The type may be undefined, opaque, or declared later in the file than its use",
            statement->getSpan());
        return nullptr;
    }

    llvm::IRBuilder<>::InsertPoint savedIP = Builder->saveIP();
    Builder->SetInsertPoint(entryBlock, entryBlock->begin());
    llvm::AllocaInst* alloca = Builder->CreateAlloca(type, nullptr, name);
    Builder->restoreIP(savedIP);
    if (isVolatile) volatileStorage.insert(alloca);
    if (isUnsignedKind(statement->getType())) unsignedStorage.insert(alloca);

    // Set alignment
    llvm::Align align = activeModule->getDataLayout().getPrefTypeAlign(type);
    if (const unsigned wanted = variableAlignment(statement->variableName); wanted > align.value()) {
        align = llvm::Align(wanted);   // `let x: T align(N)`
    }
    alloca->setAlignment(align);

    // --- Handle initialization ---
    if (std::getenv("OS_TRACE_DEFAULTS")) fprintf(stderr, "[defaults] local '%s' value=%s nullInit=%d type=%s\n", name.c_str(), statement->getValue() ? typeid(*statement->getValue()).name() : "none", (int)implicitNullInit, statement->getType() ? statement->getType()->toString().c_str() : "?");
    // Patch 23: `let x: T;` arrives with an implicit null value; when field defaults apply, take the no-initializer
    // branch below (zero fill + stores of the defaults) instead of codegen of the null placeholder.
    const bool takeDefaultsBranch = implicitNullInit && (structDefaultsApply() || type == closureStructType());
    if (statement->getValue() && !takeDefaultsBranch) {
        if (type->isArrayTy()) {
            if (auto arrayLit = std::dynamic_pointer_cast<FixedArrayExpression>(statement->getValue())) {
                llvm::ArrayType* arrayType = llvm::cast<llvm::ArrayType>(type);
                std::vector<llvm::Value*> elements;
                for (const auto& elem : arrayLit->elements) {
                    llvm::Value* ev = this->codegen(elem, scope);
                    if (!ev) return nullptr; // error already reported
                    elements.push_back(ev);
                }
                createFixedArrayInPlace(alloca, arrayType, elements);
            } else {
                llvm::Value* rhs = codegen(statement->getValue(), scope);
                if (!rhs) return nullptr;
                if (rhs->getType()->isPointerTy() && !type->isPointerTy()) {
                    // aggregates evaluate to their address; copy the value
                    rhs = Builder->CreateLoad(type, rhs);
                }
                Builder->CreateStore(rhs, alloca, isVolatile);
            }
        } else {
            const size_t dtorDepthBeforeInit = dtorScopes_.size();
            const size_t dtorCountBeforeInit = dtorScopes_.empty() ? 0 : dtorScopes_.back().size();
            llvm::Value* initValue = codegen(statement->getValue(), scope);
            if (!initValue) return nullptr; // error already reported

            // `let s: T = T(..)`: the constructor call builds a temporary and registers it for destruction. The value is
            // copied into `s`, which is registered below, so the temporary must stop being an owner (else it is destroyed twice).
            // Only an entry that THIS initializer just registered counts: `let s: T = other;` registers nothing.
            llvm::Value* freshTemp = nullptr;
            if (!dtorScopes_.empty() && dtorScopes_.size() == dtorDepthBeforeInit &&
                dtorScopes_.back().size() == dtorCountBeforeInit + 1) {
                const DtorLocal& added = dtorScopes_.back().back();
                if (added.ptr && !added.deferred && added.ptr->stripPointerCasts() == initValue->stripPointerCasts())
                    freshTemp = initValue;
            }

            // `let c: closure(T) => R = f;`: a function name (plain or capturing local function) becomes { code, env }
            if (type == closureStructType()) {
                if (auto* fn = llvm::dyn_cast<llvm::Function>(initValue)) {
                    initValue = makeClosureValue(fn);
                    if (!initValue) return nullptr;
                }
            }

            if (initValue->getType() != type && !llvm::isa<llvm::AllocaInst>(initValue)) {
                initValue = generateCast(initValue, type, isUnsignedSource(statement->getValue()));
                if (!initValue) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify initializer type is compatible with variable '%s' type '%s'\n"
                        "2. Check initializer expression\n"
                        "3. Ensure proper type casting",
                        name.c_str(), debugType(type).c_str()
                    );
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("Failed to cast initializer for variable '%s'",
                                         name.c_str()),
                        suggestion,
                        statement->getSpan()
                    );
                    return nullptr;
                }
            }
            
            if (initValue->getType() != alloca->getAllocatedType()) {
                if (llvm::isa<llvm::AllocaInst>(initValue) &&
                    initValue->getType()->isPointerTy() &&
                    !alloca->getAllocatedType()->isPointerTy()) {
                    // aggregates evaluate to their address; copy the value
                    initValue = Builder->CreateLoad(alloca->getAllocatedType(), initValue);
                } else {
                    initValue = generateCast(initValue, alloca->getAllocatedType(), isUnsignedSource(statement->getValue()));
                }
                if (!initValue) {
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("Failed to convert initializer for variable '%s' to type '%s'",
                                         name.c_str(), debugType(alloca->getAllocatedType()).c_str()),
                        "Check that the initializer type matches the variable type",
                        statement->getSpan()
                    );
                    return nullptr;
                }
            }
            
            if (!freshTemp) initValue = copyOwnedStruct(initValue, alloca->getAllocatedType());
            llvm::StoreInst* store = Builder->CreateStore(initValue, alloca, isVolatile);
            store->setAlignment(align);
            if (freshTemp) unregisterDtorLocal(freshTemp);   // `alloca` now owns the object
        }
    } else {
        llvm::Value* zeroInit = llvm::Constant::getNullValue(type);
        Builder->CreateStore(zeroInit, alloca);

        // `let r: R;` of a struct with field defaults: store them over the zero fill.
        // A derived class has its base embedded as element 0 (`__base`): that element is initialised by the
        // constructor chain below, never from the defaults list (whose entry for it is a null placeholder).
        std::unordered_map<std::string, std::string>& classBaseNames();
        auto* declSt = llvm::dyn_cast<llvm::StructType>(type);
        const bool derivedClass = declSt && declSt->hasName() && classBaseNames().count(declSt->getName().str()) > 0;
        std::vector<llvm::Value*> defaults;
        if (structDefaultsApply() && collectStructDefaults(defaults)) {
            auto* st = llvm::cast<llvm::StructType>(type);
            for (unsigned i = 0; i < defaults.size(); ++i) {
                if (i == 0 && derivedClass) continue;
                llvm::Value* v = fitToField(defaults[i], st->getElementType(i));
                if (!v) continue;   // incompatible default: leave this field zero
                Builder->CreateStore(v, Builder->CreateStructGEP(st, alloca, i));
            }
        }
        // A derived class: run its zero-argument constructor, which stores the base's field defaults and calls
        // Base.constructor (the same chain `D()` runs). Without it `let d: D;` left the inherited fields zero.
        if (derivedClass && implicitNullInit && structDefaultsApply() && Builder->GetInsertBlock()) {
            llvm::Function* zeroCtor = nullptr;
            const std::string ctorPrefix = declSt->getName().str() + ".constructor";
            for (llvm::Function& f : Builder->GetInsertBlock()->getModule()->functions()) {
                if (f.getName().starts_with(ctorPrefix) && f.arg_size() == 1) { zeroCtor = &f; break; }
            }
            if (zeroCtor) Builder->CreateCall(zeroCtor, { alloca });
            else DEBUG_LOG("[defaults] derived class '" + declSt->getName().str() + "' has no emitted zero-argument constructor yet");
        }
    }

    // Function-pointer locals need "*<name>" registered so a call like `tf(v)`
    // can resolve the LLVM function type in createCall. Parameters get this in
    // generateFunctionBody; locals need it here.
    if (statement->getType() && statement->getType()->isFunction()) {
        llvm::Type* fnType = resolveLLVMType(statement->getType());
        if (fnType) activeScope->addType("*" + name, callTypeForFunctionVariable(statement->getType(), fnType));
    }

    if (debugInfo_) debugInfo_->declareLocal(*Builder, alloca, name, makeDebugTypeHint(statement->getType()), statement->getSpan());
    activeScope->set(name, alloca);
    registerDtorLocal(alloca, alloca->getAllocatedType());   // struct locals with ~destructor() are destroyed at scope end
    DEBUG_LOG("Local variable '" + name + "' allocated and initialized");
    return alloca;
}

llvm::Value* IRGenerator::getVariable(const std::string& name, bool extractValue) {
    llvm::Value* val = activeScope->get(name);
    if (!val) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Variable '%s' not found in scope", name.c_str()),
            "Verify the variable is declared and in scope",
            FileSpan()
        );
        return nullptr;
    }

    llvm::Value* loaded;
    if (llvm::AllocaInst* alloca = llvm::dyn_cast<llvm::AllocaInst>(val)) {
        auto* load = Builder->CreateLoad(alloca->getAllocatedType(), alloca, name + ".val");
        if (volatileStorage.count(val)) load->setVolatile(true);
        loaded = load;
    } else if (llvm::GlobalVariable* gvar = llvm::dyn_cast<llvm::GlobalVariable>(val)) {
        auto* load = Builder->CreateLoad(gvar->getValueType(), gvar, name + ".val");
        if (volatileStorage.count(val)) load->setVolatile(true);
        loaded = load;
    } else {
        loaded = val;
    }

    if (extractValue && isNullableStruct(loaded->getType())) {
        return Builder->CreateExtractValue(loaded, 1);
    }

    if (unsignedStorage.count(val) && loaded->getType()->isIntegerTy()) {
        unsignedValues.insert(loaded);   // u8/u16/u32/u64 local or global: widen with zext
    }

    return loaded;
}

llvm::Value* IRGenerator::createConstant(const std::string& name, llvm::Type* type, llvm::Value* value) {
    activeScope->setConstant(name, value);
    return value;
}

llvm::Value* IRGenerator::createDynamicVariable(const std::string& name, llvm::Value* value) {
    if (!value || !Builder->GetInsertBlock()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Cannot create dynamic variable '%s'", name.c_str()),
            "Value or insertion point is missing",
            FileSpan()
        );
        return nullptr;
    }
    llvm::IRBuilder<> builder(Builder->GetInsertBlock());
    llvm::AllocaInst* alloca = builder.CreateAlloca(value->getType(), nullptr, name);
    builder.CreateStore(value, alloca);
    activeScope->set(name, alloca);
    return alloca;
}

llvm::Value* IRGenerator::reassign(const std::string& name, llvm::Value* newValue) {
    llvm::Value* target = activeScope->get(name);
    if (!target || !newValue) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Cannot reassign '%s'", name.c_str()),
            "Verify the variable exists and the new value is valid",
            FileSpan()
        );
        return nullptr;
    }
    Builder->CreateStore(newValue, target);
    return newValue;
}

llvm::Value* IRGenerator::createDynamicConstant(const std::string& name, llvm::Value* value) {
    activeScope->setConstant(name, value);
    return value;
}

llvm::Value* IRGenerator::assignDynamicVariable(const std::string& name, llvm::Value* newValue) {
    if (!newValue) return nullptr;
    auto it = runtimeVariables.find(name);
    if (it != runtimeVariables.end()) {
        delete it->second; // Free old value
    }

    if (llvm::ConstantInt* intVal = llvm::dyn_cast<llvm::ConstantInt>(newValue)) {
        runtimeVariables[name] = new DynamicValue(intVal->getSExtValue());
    } else if (llvm::ConstantFP* floatVal = llvm::dyn_cast<llvm::ConstantFP>(newValue)) {
        runtimeVariables[name] = new DynamicValue(floatVal->getValueAPF().convertToDouble());
    } else {
        // Assume it's a string (you need proper string handling)
        runtimeVariables[name] = new DynamicValue("string_value_placeholder");
    }

    return newValue;
}

llvm::Value* IRGenerator::getDynamicVariable(const std::string& name) {
    llvm::AllocaInst* alloca = llvm::dyn_cast_or_null<llvm::AllocaInst>(activeScope->get(name));
    if (!alloca) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify variable '%s' is defined as a local variable\n"
            "2. Check variable declaration\n"
            "3. Ensure variable is in scope",
            name.c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Variable '%s' is not an AllocaInst", name.c_str()),
            suggestion,
            FileSpan() // Default span as no statement context
        );
        return nullptr;
    }
    return Builder->CreateLoad(alloca->getAllocatedType(), alloca, name);
}

llvm::Value* IRGenerator::generateOpaqueDynamicVariable(const std::string& name, llvm::Value* value) {
    llvm::Type* int8PtrType = llvm::PointerType::get(*Context, 0);
    llvm::Value* castedValue = Builder->CreateBitCast(value, int8PtrType);

    llvm::AllocaInst* alloca = Builder->CreateAlloca(int8PtrType, nullptr, name);
    Builder->CreateStore(castedValue, alloca);

    activeScope->set(name, alloca);
    return alloca;
}

llvm::Value* IRGenerator::getAddressOf(const std::string& varname) {
    return activeScope->get(varname);
}

llvm::Value* IRGenerator::getReferenceToVariable(const std::string& varname) {
    if (activeScope->exists(varname)) {
        return activeScope->get(varname);
    }
    
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Verify variable '%s' is defined in scope\n"
        "2. Check for correct variable declaration\n"
        "3. Ensure variable is accessible",
        varname.c_str()
    );
    console.reportError(
        Console::RUNTIME_ERROR,
        Console::formatString("Cannot get reference to: '%s'", varname.c_str()),
        suggestion,
        FileSpan() // Default span as no statement context
    );
    return nullptr;
}

}