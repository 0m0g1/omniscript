#pragma once
// Place next to the other headers (e.g. include/omniscript/AsmEmit.h).
//
// Turns an AsmExpression into LLVM inline assembly. It is deliberately free of IRGenerator internals: the
// caller evaluates each operand expression to an llvm::Value* (in order, as `e.inputs`) and passes them in.
//
//   AsmEmitResult r = emitInlineAsm(*Builder, *asmExpr, inputValues, outputLLVMType /* nullptr when no output */);
//   if (!r.error.empty()) { console.reportError(Console::SEMANTIC_ERROR, r.error, asmExpr->getSpan()); return nullptr; }
//   return r.value;       // nullptr is not an error for a void asm: check r.error
//
// Include this AFTER <omniscript/Expressions/LiteralExpressions.h> (it needs AsmExpression).
//
// Rules implemented here:
//  - Intel syntax unless the node says att; always `sideeffect`; `~{memory}` is added unless already listed.
//  - A `{reg}` constraint with a known x86 register coerces integer operands to that register's width
//    (zext/trunc), and pointers to 64-bit registers are passed as integers. The output is converted back
//    to the declared type, so `"={al}"(u8)` and `"={al}"(int)` both work.
//  - An unknown register name in `{...}` is a clear error instead of an LLVM abort.
#include <llvm/IR/IRBuilder.h>
#include <llvm/IR/InlineAsm.h>
#include <llvm/IR/DerivedTypes.h>
#include <llvm/Support/Error.h>
#include <type_traits>
#include <algorithm>
#include <cctype>
#include <string>
#include <vector>

namespace Omniscript {

struct AsmEmitResult {
    llvm::Value* value = nullptr;   // the asm result (nullptr for a void asm)
    std::string error;              // non-empty on failure
};

// LLVM changed InlineAsm::verify's return type across releases (bool in old, llvm::Error in new).
// This wrapper accepts either. Returns true when the constraints are valid.
template <typename R> inline bool asmVerdict(R&& r, std::string* why, std::true_type /*isBool*/) {
    return static_cast<bool>(r);
}
template <typename R> inline bool asmVerdict(R&& r, std::string* why, std::false_type) {
    if (r) { std::string m = llvm::toString(std::move(r)); if (why) *why = m; return false; }  // Error: true == failed
    return true;
}
template <typename T>
inline bool asmVerifyImpl(int, llvm::FunctionType* f, const std::string& c, std::string* why, decltype(T::verify(f, c))* = nullptr) {
    auto r = T::verify(f, c);
    return asmVerdict(std::move(r), why, std::is_same<decltype(r), bool>{});
}
template <typename T>
inline bool asmVerifyImpl(long, llvm::FunctionType* f, const std::string& c, std::string* why, decltype(T::Verify(f, c))* = nullptr) {
    return T::Verify(f, c);
}
inline bool asmVerifyConstraints(llvm::FunctionType* f, const std::string& c, std::string* why = nullptr) {
    return asmVerifyImpl<llvm::InlineAsm>(0, f, c, why);
}

// Width in bits of an x86 register name, or 0 if it is not a general-purpose register.
inline unsigned asmRegisterBits(const std::string& name) {
    static const char* b8[]  = {"al","bl","cl","dl","ah","bh","ch","dh","sil","dil","bpl","spl",
                                "r8b","r9b","r10b","r11b","r12b","r13b","r14b","r15b",
                                "r8l","r9l","r10l","r11l","r12l","r13l","r14l","r15l"};
    static const char* b16[] = {"ax","bx","cx","dx","si","di","bp","sp",
                                "r8w","r9w","r10w","r11w","r12w","r13w","r14w","r15w"};
    static const char* b32[] = {"eax","ebx","ecx","edx","esi","edi","ebp","esp",
                                "r8d","r9d","r10d","r11d","r12d","r13d","r14d","r15d"};
    static const char* b64[] = {"rax","rbx","rcx","rdx","rsi","rdi","rbp","rsp",
                                "r8","r9","r10","r11","r12","r13","r14","r15"};
    auto in = [&](const char* const* list, size_t n) {
        for (size_t i = 0; i < n; ++i) if (name == list[i]) return true;
        return false;
    };
    if (in(b8,  sizeof(b8)  / sizeof(*b8)))  return 8;
    if (in(b16, sizeof(b16) / sizeof(*b16))) return 16;
    if (in(b32, sizeof(b32) / sizeof(*b32))) return 32;
    if (in(b64, sizeof(b64) / sizeof(*b64))) return 64;
    return 0;
}

// Any register or pseudo-register name LLVM accepts inside "{...}" or "~{...}" on x86.
inline bool asmKnownRegister(const std::string& name) {
    if (asmRegisterBits(name)) return true;
    static const char* special[] = {"memory","cc","flags","dirflag","fpsr","eflags","rflags","rip","eip"};
    for (const char* s : special) if (name == s) return true;
    // xmm0-31, ymm0-31, zmm0-31, st(0-7), mm0-7, k0-7
    auto numbered = [&](const std::string& prefix, int maxN) {
        if (name.size() <= prefix.size() || name.compare(0, prefix.size(), prefix) != 0) return false;
        for (size_t i = prefix.size(); i < name.size(); ++i) if (!std::isdigit((unsigned char)name[i])) return false;
        return std::stoi(name.substr(prefix.size())) <= maxN;
    };
    return numbered("xmm", 31) || numbered("ymm", 31) || numbered("zmm", 31) ||
           numbered("st", 7) || numbered("mm", 7) || numbered("k", 7);
}

inline AsmEmitResult emitInlineAsm(llvm::IRBuilder<>& b,
                                   const AsmExpression& e,
                                   std::vector<llvm::Value*> inputs,
                                   llvm::Type* declaredResult) {
    AsmEmitResult result;
    llvm::LLVMContext& ctx = b.getContext();

    if (inputs.size() != e.inputs.size()) { result.error = "internal error: asm operand count mismatch"; return result; }
    if (e.outputs.size() > 1) { result.error = "asm supports at most one output in this version"; return result; }

    // Validate every {register} named in a constraint.
    auto checkConstraint = [&](const std::string& c) -> std::string {
        const size_t open = c.find('{');
        if (open == std::string::npos) return "";
        const size_t close = c.find('}', open);
        if (close == std::string::npos) return "asm constraint '" + c + "' is missing a closing '}'";
        std::string reg = c.substr(open + 1, close - open - 1);
        std::transform(reg.begin(), reg.end(), reg.begin(), [](unsigned char ch) { return (char)std::tolower(ch); });
        if (!asmKnownRegister(reg)) return "unknown register '" + reg + "' in asm constraint '" + c + "'";
        return "";
    };
    for (const auto& o : e.outputs) if (auto m = checkConstraint(o.constraint); !m.empty()) { result.error = m; return result; }
    for (const auto& i : e.inputs)  if (auto m = checkConstraint(i.constraint); !m.empty()) { result.error = m; return result; }
    for (const auto& c : e.clobbers) if (auto m = checkConstraint(AsmExpression::clobberConstraint(c)); !m.empty()) { result.error = m; return result; }

    // Coerce operands to the width of the register they are bound to.
    llvm::Type* i64 = llvm::Type::getInt64Ty(ctx);
    for (size_t k = 0; k < inputs.size(); ++k) {
        llvm::Value* v = inputs[k];
        if (!v) { result.error = "asm operand " + std::to_string(k) + " has no value"; return result; }
        const std::string& c = e.inputs[k].constraint;
        const size_t open = c.find('{'), close = c.find('}');
        unsigned bits = 0;
        if (open != std::string::npos && close != std::string::npos) {
            std::string reg = c.substr(open + 1, close - open - 1);
            std::transform(reg.begin(), reg.end(), reg.begin(), [](unsigned char ch) { return (char)std::tolower(ch); });
            bits = asmRegisterBits(reg);
        }
        llvm::Type* t = v->getType();
        if (!t->isIntegerTy() && !t->isPointerTy()) {
            result.error = "asm input " + std::to_string(k) + " must be an integer or a pointer";
            return result;
        }
        if (bits) {
            if (t->isPointerTy()) {
                if (bits != 64) { result.error = "a pointer can only be bound to a 64-bit register (" + c + ")"; return result; }
                v = b.CreatePtrToInt(v, i64);
            } else {
                llvm::Type* want = llvm::Type::getIntNTy(ctx, bits);
                const unsigned have = t->getIntegerBitWidth();
                if (have < bits)      v = b.CreateZExt(v, want);   // value signedness is not known here: zero-extend
                else if (have > bits) v = b.CreateTrunc(v, want);
            }
        }
        inputs[k] = v;
    }

    // Result type: the register's width for an integer output, so the asm itself always type-checks.
    llvm::Type* asmResult = llvm::Type::getVoidTy(ctx);
    if (!e.outputs.empty()) {
        if (!declaredResult || declaredResult->isVoidTy()) { result.error = "asm output has no usable type"; return result; }
        asmResult = declaredResult;
        const std::string& c = e.outputs[0].constraint;
        const size_t open = c.find('{'), close = c.find('}');
        if (open != std::string::npos && close != std::string::npos) {
            std::string reg = c.substr(open + 1, close - open - 1);
            std::transform(reg.begin(), reg.end(), reg.begin(), [](unsigned char ch) { return (char)std::tolower(ch); });
            if (const unsigned bits = asmRegisterBits(reg)) {
                if (declaredResult->isIntegerTy() || declaredResult->isPointerTy()) asmResult = llvm::Type::getIntNTy(ctx, bits);
            }
        }
        if (!asmResult->isIntegerTy() && !asmResult->isPointerTy() && !asmResult->isFloatingPointTy()) {
            result.error = "asm output type must be an integer, pointer or float"; return result;
        }
    }

    std::vector<llvm::Type*> argTypes;
    for (auto* v : inputs) argTypes.push_back(v->getType());
    llvm::FunctionType* fty = llvm::FunctionType::get(asmResult, argTypes, false);

    std::string constraints = e.llvmConstraints();
    const bool listsMemory = std::any_of(e.clobbers.begin(), e.clobbers.end(), [](const std::string& c) {
        return c == "memory" || c == "~{memory}" || c == "{memory}";
    });
    if (!listsMemory) constraints += (constraints.empty() ? "" : ",") + std::string("~{memory}");

    std::string why;
    if (!asmVerifyConstraints(fty, constraints, &why)) {
        result.error = "invalid asm constraints '" + constraints + "' for the given operands (check the register list and operand count)" + (why.empty() ? "" : ": " + why);
        return result;
    }

    llvm::InlineAsm* ia = llvm::InlineAsm::get(
        fty, e.text, constraints, /*hasSideEffects=*/true, /*isAlignStack=*/false,
        e.attDialect ? llvm::InlineAsm::AD_ATT : llvm::InlineAsm::AD_Intel);
    llvm::Value* call = b.CreateCall(fty, ia, inputs);

    if (e.outputs.empty()) return result;   // void asm

    // Convert the register-width value to the declared type.
    llvm::Value* out = call;
    if (asmResult != declaredResult) {
        if (declaredResult->isPointerTy())      out = b.CreateIntToPtr(call, declaredResult);
        else if (declaredResult->isIntegerTy()) {
            const unsigned have = asmResult->getIntegerBitWidth(), want = declaredResult->getIntegerBitWidth();
            out = have > want ? b.CreateTrunc(call, declaredResult) : have < want ? b.CreateZExt(call, declaredResult) : call;
        }
    }
    result.value = out;
    return result;
}

} // namespace Omniscript