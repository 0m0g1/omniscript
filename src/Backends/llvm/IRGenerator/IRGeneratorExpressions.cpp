#include <functional>
#include <omniscript/Backends/LLVM/IRGenerator.h>

namespace Omniscript {
// Nullable<T> is lowered as an *unnamed* literal struct { i1 hasValue, T value } (see resolveLLVMType).
// Checked structurally here so this does not depend on isNullableStruct()'s exact rules.
static bool looksNullable(llvm::Type* t) {
    auto* st = llvm::dyn_cast<llvm::StructType>(t);
    return st && !st->hasName() && st->getNumElements() == 2 && st->getElementType(0)->isIntegerTy(1);
}

llvm::Value* IRGenerator::createUnaryExpression(llvm::Value* operand, TokenTypes op, bool isPostfix) {
    if (!operand) {
        console.reportError(Console::SEMANTIC_ERROR, "Invalid unary operation", FileSpan{});
        return nullptr;
    };

    // Handle numeric operations (both integer and floating point)
    auto handleNumericUnary = [&](auto createOp) -> llvm::Value* {
        if (operand->getType()->isIntegerTy()) {
            return createOp(operand, "unarytmp");
        } else if (operand->getType()->isFloatingPointTy()) {
            return createOp(operand, "funarytmp");
        }
        return nullptr;
    };

    switch (op) {
        case TokenTypes::Plus:
            return operand; // +x is just x

        case TokenTypes::Minus:
            return handleNumericUnary([&](auto val, auto name) {
                return val->getType()->isIntegerTy() 
                    ? Builder->CreateNeg(val, name)
                    : Builder->CreateFNeg(val, name);
            });

        case TokenTypes::LogicalNot:
            return Builder->CreateNot(Builder->CreateICmpNE(
                operand, 
                llvm::ConstantInt::get(operand->getType(), 0),
                "booltmp"
            ), "nottmp");

        case TokenTypes::Tilde:
            return Builder->CreateNot(operand, "bwnottmp");

        case TokenTypes::Increment:
        case TokenTypes::Decrement: {
            llvm::Value* one = llvm::ConstantInt::get(operand->getType(), 1);
            llvm::Value* delta = (op == TokenTypes::Increment) ? one : Builder->CreateNeg(one, "deltatmp");
            llvm::Value* newVal = Builder->CreateAdd(operand, delta, "incdec");
            
            // For variables, store the new value
            if (auto* load = llvm::dyn_cast<llvm::LoadInst>(operand)) {
                Builder->CreateStore(newVal, load->getPointerOperand());
            }
            
            return isPostfix ? operand : newVal;
        }

        case TokenTypes::BitwiseAnd:
            return operand;

        default:
            console.reportError(Console::TYPE_ERROR, "Unknown unary operator '" + getTokenTypeName(op) + "'.", FileSpan{});
            return nullptr;
    }
    return nullptr;
}

llvm::Value* IRGenerator::createBinaryExpression(llvm::Value* left, TokenTypes op, llvm::Value* right, bool isUnsigned) {
    if (!left || !right) {
        console.reportError(Console::SEMANTIC_ERROR, "Invalid binary operation.", FileSpan{});
        return nullptr;
    };

    // Nullable == null or null == Nullable
    if (op == TokenTypes::Equals || op == TokenTypes::NotEquals) {
        bool isEqualOp = (op == TokenTypes::Equals);

        // A `null` literal reaches here in several shapes depending on how it was generated:
        // void, a null pointer constant (Kind::Null lowers to ptr), or an all-zero / hasValue=false
        // Nullable constant. Nullable layout is { i1 hasValue, T value }.
        auto isNullLiteral = [&](llvm::Value* v) -> bool {
            if (v->getType()->isVoidTy()) return true;
            if (llvm::isa<llvm::ConstantPointerNull>(v)) return true;
            // `null` lowered as the zero value of some struct type (e.g. `%Res zeroinitializer`
            // when the expected type was the pointee of `Res*?`). A zero aggregate is never a real
            // operand of == against a nullable, so treat it as the null literal.
            if (v->getType()->isStructTy() && llvm::isa<llvm::ConstantAggregateZero>(v)) return true;
            if (looksNullable(v->getType())) {
                if (llvm::isa<llvm::ConstantAggregateZero>(v)) return true;
                if (auto* cs = llvm::dyn_cast<llvm::ConstantStruct>(v)) {
                    auto* flag = llvm::dyn_cast<llvm::ConstantInt>(cs->getOperand(0));
                    return flag && flag->isZero();
                }
            }
            return false;
        };

        // Left is nullable, right is null
        if (looksNullable(left->getType()) && isNullLiteral(right)) {
            llvm::Value* hasValue = Builder->CreateExtractValue(left, {0}, "hasValue");
            return Builder->CreateICmpEQ(
                hasValue, 
                Builder->getInt1(!isEqualOp),  // Equal -> false (is null), NotEqual -> true (is not null)
                isEqualOp ? "nonnull" : "isnull"
            );
        }

        // Right is nullable, left is null
        if (looksNullable(right->getType()) && isNullLiteral(left)) {
            llvm::Value* hasValue = Builder->CreateExtractValue(right, {0}, "hasValue");
            return Builder->CreateICmpEQ(
                hasValue, 
                Builder->getInt1(!isEqualOp),
                isEqualOp ? "nonnull" : "isnull"
            );
        }

        // Nullable == Nullable (neither side is a null literal):
        // equal when both are null, or both have a value and the values match.
        if (looksNullable(left->getType()) && looksNullable(right->getType())) {
            llvm::Value* lHas = Builder->CreateExtractValue(left, {0}, "lhasValue");
            llvm::Value* rHas = Builder->CreateExtractValue(right, {0}, "rhasValue");
            llvm::Value* lVal = Builder->CreateExtractValue(left, {1}, "lvalue");
            llvm::Value* rVal = Builder->CreateExtractValue(right, {1}, "rvalue");
            if (!lVal->getType()->isIntOrIntVectorTy() && !lVal->getType()->isPtrOrPtrVectorTy()) {
                console.reportError(Console::TYPE_ERROR,
                    "Cannot compare two nullable values of type '" + debugType(lVal->getType()) +
                    "' with '=='; compare against null or compare the fields instead.", FileSpan{});
                return nullptr;
            }
            llvm::Value* bothNull = Builder->CreateAnd(Builder->CreateNot(lHas), Builder->CreateNot(rHas));
            llvm::Value* bothSame = Builder->CreateAnd(Builder->CreateAnd(lHas, rHas), Builder->CreateICmpEQ(lVal, rVal));
            llvm::Value* eq = Builder->CreateOr(bothNull, bothSame, "nullable_eq");
            return isEqualOp ? eq : Builder->CreateNot(eq, "nullable_ne");
        }

        // Nullable == Non-nullable
        if (looksNullable(left->getType()) && !looksNullable(right->getType()) && !right->getType()->isVoidTy()) {
            llvm::Value* leftHasValue = Builder->CreateExtractValue(left, {0}, "hasValue");
            llvm::Value* leftValue = Builder->CreateExtractValue(left, {1}, "value");

            // if (!left.hasValue) return false;
            llvm::Value* checkHasValue = Builder->CreateICmpEQ(leftHasValue, Builder->getInt1(true));
            llvm::Value* checkValue = Builder->CreateICmpEQ(leftValue, right);

            return Builder->CreateAnd(checkHasValue, checkValue);
        }

        // Non-nullable == Nullable
        if (!looksNullable(left->getType()) && looksNullable(right->getType()) && !left->getType()->isVoidTy()) {
            llvm::Value* rightHasValue = Builder->CreateExtractValue(right, {0}, "hasValue");
            llvm::Value* rightValue = Builder->CreateExtractValue(right, {1}, "value");

            llvm::Value* checkHasValue = Builder->CreateICmpEQ(rightHasValue, Builder->getInt1(true));
            llvm::Value* checkValue = Builder->CreateICmpEQ(left, rightValue);

            return Builder->CreateAnd(checkHasValue, checkValue);
        }
    }

    // C-style integer promotion (BUG-002/003): an integer operand narrower than int becomes i32 before the
    // operator, so `u8 250 + u8 10` is 260 and `i8 x < 200` compares against 200, not the wrapped -56.
    // Unsigned operands (the AST flag, or a value loaded from an unsigned variable) zero-extend.
    // A compound assignment (`x += 10`) narrows the result back when it is stored.
    if (op != TokenTypes::LogicalAnd && op != TokenTypes::LogicalOr) {
        auto promote = [&](llvm::Value*& v) {
            llvm::Type* t = v->getType();
            if (!t->isIntegerTy()) return;
            unsigned w = t->getIntegerBitWidth();
            if (w <= 1 || w >= 32) return;   // bool stays bool; int and wider are untouched
            const bool u = isUnsigned || unsignedValues.count(v) > 0;
            v = u ? Builder->CreateZExt(v, Builder->getInt32Ty(), "promote")
                  : Builder->CreateSExt(v, Builder->getInt32Ty(), "promote");
        };
        if (left->getType()->isIntegerTy() && right->getType()->isIntegerTy()) {
            promote(left);
            promote(right);
        }
    }

    // LLVM requires both operands of an arithmetic / bitwise / comparison instruction to have the
    // same type. Mixed-width integers happen when a literal (i32) meets a wider value (e.g. u64 `len == 0`).
    if (op != TokenTypes::LogicalAnd && op != TokenTypes::LogicalOr &&
        left->getType()->isIntegerTy() && right->getType()->isIntegerTy() &&
        left->getType() != right->getType() &&
        left->getType()->getIntegerBitWidth() > 1 && right->getType()->getIntegerBitWidth() > 1) {
        unsigned lw = left->getType()->getIntegerBitWidth();
        unsigned rw = right->getType()->getIntegerBitWidth();
        if (llvm::isa<llvm::ConstantInt>(right)) {
            // Literal on the right: take the left operand's type.
            right = isUnsigned ? Builder->CreateZExtOrTrunc(right, left->getType(), "litcast") : Builder->CreateSExtOrTrunc(right, left->getType(), "litcast");
        } else if (llvm::isa<llvm::ConstantInt>(left)) {
            left = isUnsigned ? Builder->CreateZExtOrTrunc(left, right->getType(), "litcast") : Builder->CreateSExtOrTrunc(left, right->getType(), "litcast");
        } else if (lw < rw) {
            // zext when the AST says the operands are unsigned (isUnsigned), sext otherwise.
            left = isUnsigned ? Builder->CreateZExt(left, right->getType(), "widen") : Builder->CreateSExt(left, right->getType(), "widen");
        } else {
            right = isUnsigned ? Builder->CreateZExt(right, left->getType(), "widen") : Builder->CreateSExt(right, left->getType(), "widen");
        }
    }

    // Mixed floating-point operands (float vs double) or float vs integer.
    // Literals adopt the other operand's type; otherwise widen to the wider FP type.
    if (op != TokenTypes::LogicalAnd && op != TokenTypes::LogicalOr) {
        llvm::Type* lt = left->getType();
        llvm::Type* rt = right->getType();
        bool lFP = lt->isFloatingPointTy(), rFP = rt->isFloatingPointTy();

        if ((lFP || rFP) && lt != rt) {
            if (lFP && rFP) {
                if (llvm::isa<llvm::ConstantFP>(right)) {
                    right = Builder->CreateFPCast(right, lt, "litfp");
                } else if (llvm::isa<llvm::ConstantFP>(left)) {
                    left = Builder->CreateFPCast(left, rt, "litfp");
                } else if (lt->getPrimitiveSizeInBits() < rt->getPrimitiveSizeInBits()) {
                    left = Builder->CreateFPExt(left, rt, "fpwiden");
                } else {
                    right = Builder->CreateFPExt(right, lt, "fpwiden");
                }
            } else if (lFP && rt->isIntegerTy() && rt->getIntegerBitWidth() > 1) {
                right = isUnsigned ? Builder->CreateUIToFP(right, lt, "i2f") : Builder->CreateSIToFP(right, lt, "i2f");
            } else if (rFP && lt->isIntegerTy() && lt->getIntegerBitWidth() > 1) {
                left = isUnsigned ? Builder->CreateUIToFP(left, rt, "i2f") : Builder->CreateSIToFP(left, rt, "i2f");
            }
        }
    }

    // == / != on structs with no `operator==`: field by field. One side may still be an address (`data[i] == v`).
    // Without this the compare is invalid IR, and generic code such as List<T>.remove cannot be built for a struct T.
    if ((op == TokenTypes::Equals || op == TokenTypes::NotEquals) &&
        (left->getType()->isStructTy() || right->getType()->isStructTy())) {
        const bool equal = op == TokenTypes::Equals;
        llvm::Value* agg = left->getType()->isStructTy() ? left : right;
        llvm::Value* other = agg == left ? right : left;
        llvm::Type* type = agg->getType();
        // `ptr == null`, where null was lowered as the zero value of the pointee.
        if (other->getType()->isPointerTy() && llvm::isa<llvm::ConstantAggregateZero>(agg)) {
            llvm::Value* none = llvm::Constant::getNullValue(other->getType());
            return equal ? Builder->CreateICmpEQ(other, none, "isnull") : Builder->CreateICmpNE(other, none, "nonnull");
        }
        if (other->getType()->isPointerTy()) other = Builder->CreateLoad(type, other, "cmp.load");
        if (other->getType() == type) {
            std::function<llvm::Value*(llvm::Value*, llvm::Value*)> same = [&](llvm::Value* a, llvm::Value* b) -> llvm::Value* {
                llvm::Type* t = a->getType();
                if (t->isStructTy() || t->isArrayTy()) {
                    const unsigned count = t->isStructTy() ? t->getStructNumElements()
                                                           : static_cast<unsigned>(t->getArrayNumElements());
                    llvm::Value* all = Builder->getTrue();
                    for (unsigned i = 0; i < count; ++i)
                        all = Builder->CreateAnd(all, same(Builder->CreateExtractValue(a, {i}), Builder->CreateExtractValue(b, {i})));
                    return all;
                }
                if (t->isFloatingPointTy()) return Builder->CreateFCmpOEQ(a, b);
                return Builder->CreateICmpEQ(a, b);
            };
            llvm::Value* result = same(agg, other);
            return equal ? result : Builder->CreateNot(result, "struct_ne");
        }
        console.reportError(Console::TYPE_ERROR, "Cannot compare a struct with a value of another type using '=='.", FileSpan{});
        return nullptr;
    }

    switch (op) {
        // Arithmetic
        case TokenTypes::Plus:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFAdd(left, right, "faddtmp")
                : Builder->CreateAdd(left, right, "addtmp");
            
        case TokenTypes::Minus:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFSub(left, right, "fsubtmp")
                : Builder->CreateSub(left, right, "subtmp");
            
        case TokenTypes::Multiply:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFMul(left, right, "fmultmp")
                : Builder->CreateMul(left, right, "multmp");
            
        case TokenTypes::Divide:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFDiv(left, right, "fdivtmp")
                : (isUnsigned ? Builder->CreateUDiv(left, right, "udivtmp") : Builder->CreateSDiv(left, right, "divtmp"));
            
        case TokenTypes::Modulo:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFRem(left, right, "fmodtmp")
                : (isUnsigned ? Builder->CreateURem(left, right, "umodtmp") : Builder->CreateSRem(left, right, "modtmp"));
            
        // Comparisons
        case TokenTypes::Equals:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpOEQ(left, right, "feqtmp")
                : Builder->CreateICmpEQ(left, right, "eqtmp");
            
        case TokenTypes::NotEquals:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpUNE(left, right, "fnetmp")
                : Builder->CreateICmpNE(left, right, "netmp");
            
        case TokenTypes::LessThan:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpOLT(left, right, "flttmp")
                : (isUnsigned ? Builder->CreateICmpULT(left, right, "ulttmp") : Builder->CreateICmpSLT(left, right, "lttmp"));
            
        case TokenTypes::LessEqual:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpOLE(left, right, "fletmp")
                : (isUnsigned ? Builder->CreateICmpULE(left, right, "uletmp") : Builder->CreateICmpSLE(left, right, "letmp"));
            
        case TokenTypes::GreaterThan:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpOGT(left, right, "fgttmp")
                : (isUnsigned ? Builder->CreateICmpUGT(left, right, "ugttmp") : Builder->CreateICmpSGT(left, right, "gttmp"));
            
        case TokenTypes::GreaterEqual:
            return left->getType()->isFloatingPointTy()
                ? Builder->CreateFCmpOGE(left, right, "fgetmp")
                : (isUnsigned ? Builder->CreateICmpUGE(left, right, "ugetmp") : Builder->CreateICmpSGE(left, right, "getmp"));
            
        // Bitwise
        case TokenTypes::BitwiseAnd:
            return Builder->CreateAnd(left, right, "andtmp");
            
        case TokenTypes::BitwiseOr:
            return Builder->CreateOr(left, right, "ortmp");
            
        case TokenTypes::BitwiseXor:
            return Builder->CreateXor(left, right, "xortmp");
            
        case TokenTypes::ShiftLeft:
            return Builder->CreateShl(left, right, "shltmp");
            
        case TokenTypes::ShiftRight: {
            if (!left->getType()->isIntegerTy())
                return nullptr; // Only valid for integers

            // Check if left is signed or unsigned
            bool isSigned = !isUnsigned; // signedness comes from the AST operand types (see caller)

            // Use arithmetic shift for signed integers, logical for unsigned
            return isSigned
                ? Builder->CreateAShr(left, right, "ashrtmp")  // arithmetic shift right
                : Builder->CreateLShr(left, right, "lshrtmp"); // logical shift right
        }

        case TokenTypes::LogicalAnd: {
            // Ensure both operands are boolean-like (i1)
            llvm::Value* lhs = Builder->CreateICmpNE(left, llvm::ConstantInt::get(left->getType(), 0), "lhscond");

            llvm::Function* function = Builder->GetInsertBlock()->getParent();

            // Create blocks
            llvm::BasicBlock* rhsBlock = llvm::BasicBlock::Create(*Context, "rhs", function);
            llvm::BasicBlock* mergeBlock = llvm::BasicBlock::Create(*Context, "landmerge", function);

            // Result variable
            llvm::PHINode* phi = nullptr;

            llvm::BasicBlock* lhsBlock = Builder->GetInsertBlock(); // Save this before setting insert point

            Builder->CreateCondBr(lhs, rhsBlock, mergeBlock);

            // RHS block
            Builder->SetInsertPoint(rhsBlock);
            llvm::Value* rhs = Builder->CreateICmpNE(right, llvm::ConstantInt::get(right->getType(), 0), "rhscond");
            Builder->CreateBr(mergeBlock);

            // Merge block
            Builder->SetInsertPoint(mergeBlock);
            phi = Builder->CreatePHI(llvm::Type::getInt1Ty(*Context), 2, "landtmp");

            // Correct incoming blocks
            phi->addIncoming(llvm::ConstantInt::getFalse(*Context), lhsBlock);
            phi->addIncoming(rhs, rhsBlock);

            return phi;
        }

        case TokenTypes::LogicalOr: {
            // Ensure both operands are boolean-like (i1)
            llvm::Value* lhs = Builder->CreateICmpNE(left, llvm::ConstantInt::get(left->getType(), 0), "lhscond");

            llvm::Function* function = Builder->GetInsertBlock()->getParent();

            // Create blocks
            llvm::BasicBlock* rhsBlock = llvm::BasicBlock::Create(*Context, "rhs", function);
            llvm::BasicBlock* mergeBlock = llvm::BasicBlock::Create(*Context, "lormerge", function);

            // Result variable
            llvm::PHINode* phi = nullptr;

            llvm::BasicBlock* lhsBlock = Builder->GetInsertBlock(); // Save this before setting insert point

            Builder->CreateCondBr(lhs, mergeBlock, rhsBlock);  // Note: reversed compared to AND

            // RHS block
            Builder->SetInsertPoint(rhsBlock);
            llvm::Value* rhs = Builder->CreateICmpNE(right, llvm::ConstantInt::get(right->getType(), 0), "rhscond");
            Builder->CreateBr(mergeBlock);

            // Merge block
            Builder->SetInsertPoint(mergeBlock);
            phi = Builder->CreatePHI(llvm::Type::getInt1Ty(*Context), 2, "lortmp");

            // Correct incoming blocks - reversed compared to AND
            phi->addIncoming(llvm::ConstantInt::getTrue(*Context), lhsBlock);
            phi->addIncoming(rhs, rhsBlock);

            return phi;
        }

        default:
            console.reportError(Console::TYPE_ERROR, "Unknown binary operator '" + getTokenTypeName(op) + "'.", FileSpan{});
            return nullptr;
        }
    return nullptr;
}

llvm::Value* IRGenerator::createTernaryExpression(llvm::Value* cond, llvm::Value* truthy, llvm::Value* falsey) {
    if (!cond || !truthy || !falsey) {
        console.reportError(Console::SEMANTIC_ERROR, "Invalid ternary operation", FileSpan{});
        return nullptr;
    };

    // Convert condition to bool if needed
    if (!cond->getType()->isIntegerTy(1)) {
        cond = Builder->CreateICmpNE(
            cond, 
            llvm::ConstantInt::get(cond->getType(), 0),
            "booltmp"
        );
    }

    // Both arms must have the same type for the PHI (`c ? u8_var : 5` gave a module verification
    // failure). Widen the narrower integer arm here, before branching: both values already exist.
    if (truthy->getType() != falsey->getType() &&
        truthy->getType()->isIntegerTy() && falsey->getType()->isIntegerTy()) {
        const bool bothUnsigned = unsignedValues.count(truthy) > 0 && unsignedValues.count(falsey) > 0;
        const bool truthyWider = truthy->getType()->getIntegerBitWidth() > falsey->getType()->getIntegerBitWidth();
        llvm::Type* common = truthyWider ? truthy->getType() : falsey->getType();
        truthy = generateCast(truthy, common);
        falsey = generateCast(falsey, common);
        if (!truthy || !falsey) return nullptr;
        if (bothUnsigned) { unsignedValues.insert(truthy); unsignedValues.insert(falsey); }
    }

    llvm::Function* fn = Builder->GetInsertBlock()->getParent();
    
    // Create blocks for the true/false/merge cases
    llvm::BasicBlock* trueBB = llvm::BasicBlock::Create(*Context, "true", fn);
    llvm::BasicBlock* falseBB = llvm::BasicBlock::Create(*Context, "false", fn);
    llvm::BasicBlock* mergeBB = llvm::BasicBlock::Create(*Context, "merge", fn);

    Builder->CreateCondBr(cond, trueBB, falseBB);

    // Emit true value
    Builder->SetInsertPoint(trueBB);
    Builder->CreateBr(mergeBB);
    trueBB = Builder->GetInsertBlock();

    // Emit false value
    Builder->SetInsertPoint(falseBB);
    Builder->CreateBr(mergeBB);
    falseBB = Builder->GetInsertBlock();

    // Create PHI node
    Builder->SetInsertPoint(mergeBB);
    llvm::PHINode* phi = Builder->CreatePHI(truthy->getType(), 2, "ternarytmp");
    phi->addIncoming(truthy, trueBB);
    phi->addIncoming(falsey, falseBB);

    if (unsignedValues.count(truthy) > 0 && unsignedValues.count(falsey) > 0) unsignedValues.insert(phi);

    return phi;
}

} // namespace Omniscript