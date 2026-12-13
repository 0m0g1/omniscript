#include "IRGenFunctionsInternal.h"

namespace Omniscript {

llvm::Function* IRGenerator::createFunction(
    const std::string& name,
    std::vector<std::shared_ptr<Expression>>& body,
    llvm::Type* returnType,
    std::vector<std::shared_ptr<Expression>>& params,
    std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>> scope,
    bool isVarArg
) {
    llvm::Function* function = registerFunction(name, returnType, params, scope, isVarArg);
    if (!function) {
        return nullptr; // a parameter or return type failed to resolve (already reported)
    }
    
    // Generate function body
    generateFunctionBody(name, function, params, body, scope);

    return function;
}

llvm::Function* IRGenerator::registerFunction(
    const std::string& name,
    llvm::Type* returnType,
    std::vector<std::shared_ptr<Expression>>& params,
    std::shared_ptr<SymbolTable<std::shared_ptr<Expression>, std::shared_ptr<Type>>> scope,
    bool isVarArg
) {
    DEBUG_LOG("Creating function: " + name + " with parameter size " + std::to_string(params.size()));

    if (!returnType) {
        console.reportError(Console::TYPE_ERROR, "Cannot create function '" + name + "': unresolved return type", FileSpan{});
        return nullptr;
    }
    
    // Create function type
    std::vector<llvm::Type*> paramTypes;
    for (int i = 0; i < params.size(); i++) {
        auto& param = params[i];
        auto type = param->getType();
        auto llvmType = resolveLLVMType(type);
        // A bare function type is not first-class; function-typed parameters are passed as pointers.
        if (llvmType && llvmType->isFunctionTy()) {
            llvmType = llvm::PointerType::getUnqual(*Context);
        }
        if (!llvmType) {
            console.reportError(Console::TYPE_ERROR, "Cannot create function '" + name + "': unresolved type for parameter '" + param->name + "'", FileSpan{});
            return nullptr;
        }
        auto parameter = std::dynamic_pointer_cast<FunctionInputExpression>(param);
        if (parameter && parameter->isVariadic) {
            llvm::Type* countType = llvm::Type::getInt32Ty(*Context);
            paramTypes.push_back(countType);
            
            std::shared_ptr<Type> intType = resolveType({"int32"});
            auto countParam = std::make_shared<FunctionInputExpression>(parameter->name + "_count", intType);
            params.insert(params.begin() + i, countParam);
            DEBUG_LOG("Resolved parameter type: " + intType->toString() + " to LLVM type: " + debugType(llvmType));
            i++;
        }
        paramTypes.push_back(llvmType);
        
        DEBUG_LOG("Resolved parameter type: " + type->toString() + " to LLVM type: " + debugType(llvmType));
    }

    DEBUG_LOG("Resolved return type LLVM: " + debugType(returnType));

    // A closure return type is allowed: `return f;` is checked in createReturn (closureEnvIsStack) so only a
    // `move(a)` closure, or a plain function, can leave the function that made it.

    llvm::FunctionType* funcType = llvm::FunctionType::get(
        returnType,
        paramTypes,
        isVarArg
    );

    // Create function
    llvm::Function* function = llvm::Function::Create(
        funcType,
        llvm::Function::ExternalLinkage,
        name,
        currentModule
    );

    // Attributes written before `function` (see FunctionAttributes.h).
    if (const auto attrs = functionAttributesFor(name); !attrs.empty()) {
        if (attrs.count("export")) {
            // The mangled definition stays what OmniScript code calls; the alias is the name C code sees.
            const std::string base = name.substr(0, name.find('('));
            const std::string plain = base.substr(base.rfind('.') + 1);
            if (currentModule->getNamedValue(plain)) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "Cannot export '" + plain + "': that C name is already taken (exported functions cannot be overloaded)",
                    getSpan());
            } else {
                llvm::GlobalAlias::create(llvm::GlobalValue::ExternalLinkage, plain, function);
            }
        }
        if (attrs.count("naked")) {
            // No prologue/epilogue: the body is only `asm("...")` and must end the function itself (ret, iretq, ...).
            function->addFnAttr(llvm::Attribute::Naked);
        }
        if (attrs.count("interrupt")) {
            const auto arch = configs.resolveTargetArch();
            const bool x86 = arch == TargetArch::X86_64 || arch == TargetArch::X86_32;
            if (!x86) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "'interrupt' functions are only supported on x86 and x86_64 targets (function '" + name + "')", FileSpan{});
            } else if (!returnType->isVoidTy()) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "An 'interrupt' function must return nothing (function '" + name + "')", FileSpan{});
            } else if (function->arg_size() < 1 || function->arg_size() > 2 || !function->getArg(0)->getType()->isPointerTy()) {
                console.reportError(Console::SEMANTIC_ERROR,
                    "An 'interrupt' function takes (frame: void*) or (frame: void*, error_code: u64): '" + name + "'", FileSpan{});
            } else {
                // x86_intrcc: the first argument is the CPU's interrupt frame, passed byval.
                llvm::Type* word = arch == TargetArch::X86_64 ? llvm::Type::getInt64Ty(*Context) : llvm::Type::getInt32Ty(*Context);
                const unsigned words = arch == TargetArch::X86_64 ? 5 : 3;   // rip cs rflags rsp ss  /  eip cs eflags
                llvm::Type* frameTy = llvm::StructType::get(*Context, std::vector<llvm::Type*>(words, word));
                function->setCallingConv(llvm::CallingConv::X86_INTR);
                function->addParamAttr(0, llvm::Attribute::getWithByValType(*Context, frameTy));
                function->addFnAttr(llvm::Attribute::NoRedZone);   // the CPU pushes the frame under the red zone
            }
        }
    }

    // `T.constructor(this, o: T&)` is the copy constructor: by-value struct arguments are copied through it.
    if (params.size() == 2 && params[1] && params[1]->getType() && params[1]->getType()->isReference()) {
        const size_t ctorPos = name.find(".constructor");
        if (ctorPos != std::string::npos) {
            auto referent = std::dynamic_pointer_cast<UserDefinedType>(params[1]->getType()->getReferencedType());
            // A generic instance from a module is `L.List_i32`, while its own `o: List<T>&` says `List_i32`.
            const std::string owner = canonicalTypeName(name.substr(0, ctorPos));
            const std::string other = referent ? canonicalTypeName(referent->name) : std::string();
            if (referent && (other == owner || owner.ends_with("." + other))) {
                function->addFnAttr("os.copyctor");
            }
        }
    }

    // Set parameter names
    unsigned idx = 0;
    bool foundArgsCount = false;
    for (auto& arg : function->args()) {
        if (idx >= params.size()) {
            console.reportError(Console::SEMANTIC_ERROR, "Parameter index out of bounds: " + std::to_string(idx), FileSpan{});
            break;
        }
        auto& param = params[idx];

        arg.setName(param->name);
        
        if (auto inpt = std::dynamic_pointer_cast<FunctionInputExpression>(param)) {
            // if (inpt->isConstant) {
            //     arg.addAttr(llvm::Attribute::ReadOnly); // <--- Mark as readonly if constant
            // }
            DEBUG_LOG("Setting function argument: " + param->name + 
                    " of kind: " + param->getType()->toString() + 
                    (inpt->isConstant ? " [const]" : ""));
        }
        idx++;
    }

    // Store function in scope
    activeScope->set(name, function);
    DEBUG_LOG("Stored function: " + name + " in scope");

    return function;
}

// ---------------------------------------------------------------------------------------------------------
// Closures v1 (capture by reference, no heap).
// A function declared inside a user function is generated at its creation point (see codegen of
// FunctionExpression). If its body touches allocas of an enclosing function, it is rebuilt with a hidden
// first parameter `ptr env`; env points to an array of the captured allocas' addresses, built in the creator.
// ---------------------------------------------------------------------------------------------------------
void IRGenerator::generateNestedFunction(const std::shared_ptr<FunctionExpression>& func, SymbolTableType scope) {
    llvm::Function* llvmFunc = Module->getFunction(func->mangledName);
    if (currentModule) {
        if (auto* f2 = currentModule->getFunction(func->mangledName)) llvmFunc = f2;
    }
    if (!llvmFunc) {
        console.reportError(Console::SEMANTIC_ERROR,
            "Function not found in module during body generation: " + func->mangledName,
            func->getSpan().start.line > 0 ? func->getSpan() : FileSpan{});
        return;
    }
    if (debugInfo_) debugInfo_->noteFunction(func->mangledName, func->name, func->getSpan());

    generateFunctionBody(func->mangledName, llvmFunc, func->parameters, func->body, scope);

    // generateFunctionBody may have erased/emptied it on an error path
    llvm::Function* generated = Module->getFunction(func->mangledName);
    if (currentModule) {
        if (auto* f2 = currentModule->getFunction(func->mangledName)) generated = f2;
    }
    if (!generated || generated->isDeclaration()) return;
    finishClosure(generated, func->name, func->isMove, func->moveArena);
    // finishClosure replaces a capturing function by a rebuilt one with the same name, so `generated` is stale here.
    llvm::Function* rebuilt = currentModule ? currentModule->getFunction(func->mangledName) : nullptr;
    if (!rebuilt) rebuilt = Module->getFunction(func->mangledName);
    auto declared = closureInfo_.find(rebuilt ? rebuilt : generated);
    if (declared != closureInfo_.end()) declared->second.span = func->getSpan();
}

}