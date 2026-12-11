#include "LiteralsInternal.h"

namespace Omniscript {

std::shared_ptr<Expression> IntegerLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::shared_ptr<Expression> result;

    if (!type) {
        DEBUG_LOG("Creating a 32-bit integer");
        type = Type::createPrimitiveType(Kind::Int32);
        result = std::make_shared<Integer<int32_t>>(static_cast<int32_t>(value));
        result->setSpan(this->getSpan());
        return result;
    }

    auto typeToCastFrom = std::make_shared<Type>(Kind::Int8);

    if (!Type::isSameOrCastableTo(typeToCastFrom, type)) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is compatible with integer values\n"
            "2. Check for valid integer type casts\n"
            "3. Verify type annotations",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("The specified type is '%s' but '%s' is an integer",
                             type->toString().c_str(), std::to_string(value).c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    } else {
        if (!type->isInteger()) {
            DEBUG_LOG("Casting integer to '" + type->toString() + "'.");
            if (type->isNullable()) {
                auto nullable = std::dynamic_pointer_cast<NullableType>(type);
                auto clone = this->clone();
                auto typed = std::dynamic_pointer_cast<TypedStatement>(clone);
                typed->setType(nullable->innerType);
                auto cast = std::make_shared<ASTCast>(clone, type);
                auto castResult = cast->express(scope);
                result = castResult;
                result->setSpan(this->getSpan());
                return result;
            }
            auto casted = castTo(type);
            if (!casted) return nullptr; // castTo already reported the error
            result = casted->express(scope);
            if (!result) return nullptr;
            result->setSpan(this->getSpan());
            return result;
        }
        DEBUG_LOG("Creating an '" + type->toString() + "' integer");
    }

    // Check for specific bit-widths using the isInteger function with optional bitwidth argument
    // Unsigned targets must produce Integer<uintN_t>: that is what carries the UInt type into the
    // variable's recorded type (Integer<intN_t> always reports IntN, which made every `let x: u32 = 5`
    // a signed variable and sent shifts, compares and widening down the signed path).
    const bool wantUnsigned = [&]() {
        switch (type->getKind()) {
            case Kind::UInt8: case Kind::UInt16: case Kind::UInt32: case Kind::UInt64:
            case Kind::Size_t:
                return true;
            default:
                return false;
        }
    }();

    // An integer literal that does not fit its 8/16/32-bit target is truncated by the casts below (BUG-004/005).
    // Warn instead of wrapping silently. 64-bit and wider targets always fit (a u64 literal arrives as the
    // reinterpreted int64). For signed targets `hi + 1` is allowed quietly: it is the magnitude of `-128`,
    // `-32768` and `-2147483648`, which may reach here before the unary minus is applied.
    {
        const int bits = type->isInteger(8) ? 8 : type->isInteger(16) ? 16 : type->isInteger(32) ? 32 : 0;
        if (bits) {
            const int64_t modulus = int64_t(1) << bits;
            const int64_t lo = wantUnsigned ? 0 : -(modulus / 2);
            const int64_t hi = wantUnsigned ? modulus - 1 : modulus / 2 - 1;
            const bool fits = value >= lo && value <= (wantUnsigned ? hi : hi + 1);
            if (!fits) {
                uint64_t w = static_cast<uint64_t>(value) & static_cast<uint64_t>(modulus - 1);
                int64_t wrapped = static_cast<int64_t>(w);
                if (!wantUnsigned && (w >> (bits - 1)) & 1) wrapped -= modulus;
                const std::string literalMessage =
                    Console::formatString("Integer literal %lld does not fit in '%s' (range %lld to %lld); it wraps to %lld",
                                          static_cast<long long>(value), type->toString().c_str(),
                                          static_cast<long long>(lo), static_cast<long long>(hi),
                                          static_cast<long long>(wrapped));
                if (SafeRegions::contains(getSpan())) {
                    // Inside `safe { }` / `safe function` an out-of-range literal is an error, not a warning.
                    console.reportError(Console::TYPE_ERROR, literalMessage,
                        "To resolve this:\n1. Use a value that fits the type\n2. Or use a wider type\n"
                        "3. This is an error inside `safe`; outside it the same code only warns",
                        getSpan());
                } else {
                    console.reportWarning(literalMessage, getSpan());
                }
            }
        }
    }

    if (type->isInteger(8)) {
        DEBUG_LOG("Creating an 8-bit integer");
        if (wantUnsigned) result = std::make_shared<Integer<uint8_t>>(static_cast<uint8_t>(value));
        else result = std::make_shared<Integer<int8_t>>(static_cast<int8_t>(value));
    }
    else if (type->isInteger(16)) {
        DEBUG_LOG("Creating a 16-bit integer");
        if (wantUnsigned) result = std::make_shared<Integer<uint16_t>>(static_cast<uint16_t>(value));
        else result = std::make_shared<Integer<int16_t>>(static_cast<int16_t>(value));
    }
    else if (type->isInteger(32)) {
        DEBUG_LOG("Creating a 32-bit integer");
        if (wantUnsigned) result = std::make_shared<Integer<uint32_t>>(static_cast<uint32_t>(value));
        else result = std::make_shared<Integer<int32_t>>(static_cast<int32_t>(value));
    }
    else if (type->isInteger(64) || type->getKind() == Kind::Size_t) {
        // Size_t reports isInteger() but not isInteger(64); it is pointer-sized (64-bit targets).
        DEBUG_LOG("Creating a 64-bit integer");
        if (wantUnsigned) result = std::make_shared<Integer<uint64_t>>(static_cast<uint64_t>(value));
        else result = std::make_shared<Integer<int64_t>>(static_cast<int64_t>(value));
    }
    else if (type->isInteger(128)) {
        DEBUG_LOG("Creating a 128-bit integer");
        result = std::make_shared<BigInt>(std::to_string(value), 128);
    }
    else if (type->isInteger(256)) {
        DEBUG_LOG("Creating a 256-bit integer");
        result = std::make_shared<BigInt>(std::to_string(value), 256);
    }
    else if (type->isInteger(512)) {
        DEBUG_LOG("Creating a 512-bit integer");
        result = std::make_shared<BigInt>(std::to_string(value), 512);
    }
    else if (type->isInteger(1024)) {
        DEBUG_LOG("Creating a 1024-bit integer");
        result = std::make_shared<BigInt>(std::to_string(value), 1024);
    }

    if (result) {
        result->setSpan(this->getSpan());
        return result;
    }

    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("No integer representation for type '%s' (value %s)",
                         type->toString().c_str(), std::to_string(value).c_str()),
        "The type reports isInteger() but matches none of the supported bit widths (8/16/32/64/128/256/512/1024).",
        getSpan()
    );
    return nullptr;
}

std::shared_ptr<Literal> IntegerLiteral::castTo(std::shared_ptr<Type> targetType) const {
    if (targetType->isPointer()) {
        return std::make_shared<PointerLiteral>(value, targetType->getPointeeType());
    }

    using Kind = Kind;

    switch (targetType->getKind()) {
    case Kind::Int8:
    case Kind::Int16:
    case Kind::Int32:
    case Kind::Int64: {
        auto val = std::make_shared<IntegerLiteral>(static_cast<int64_t>(value));
        val->setType(targetType);
        val->setSpan(this->getSpan());
        return val;
    }

    case Kind::Half: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<_Float16>(value));
        lit->isFloat16 = true;
        return lit;
    }
    case Kind::Float: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<float>(value));
        lit->isFloat32 = true;
        return lit;
    }
    case Kind::Double: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<double>(value));
        lit->isFloat64 = true;
        return lit;
    }
    case Kind::FP128:
    case Kind::PPC_FP128: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<__float128>(value));
        lit->isFloat128 = true;
        return lit;
    }
    case Kind::X86_FP80: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<long double>(value));
        lit->isFloat80 = true;
        return lit;
    }

    case Kind::Bool:
        return std::make_shared<BoolLiteral>(value != 0);

    case Kind::Char:
    case Kind::Char16:
    case Kind::Char32:
        return std::make_shared<CharacterLiteral>(static_cast<char32_t>(value));

    default:
        // Any other integer type (e.g. the unsigned kinds UInt8..UInt64 / `uint`):
        // keep the value and retype the literal; IntegerLiteral::express picks the width.
        if (targetType->isInteger()) {
            auto val = std::make_shared<IntegerLiteral>(static_cast<int64_t>(value));
            val->setType(targetType);
            val->setSpan(this->getSpan());
            return val;
        }
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify target type '%s' is valid for integer casting\n"
            "2. Check for supported cast operations\n"
            "3. Ensure correct type hierarchy",
            targetType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast an int to a '%s'",
                             targetType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
}

std::shared_ptr<Expression> FloatLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::shared_ptr<Expression> result;

    // Default to 128-bit float if type is not specified
    if (!type) {
        if (isFloat16) {
            type = Type::createPrimitiveType(Kind::Half);
        }
        else if (isFloat32) {
            type = Type::createPrimitiveType(Kind::Float);
        }
        else if (isFloat64) {
            type = Type::createPrimitiveType(Kind::Double);
        }
        else if (isFloat80) {
            type = Type::createPrimitiveType(Kind::X86_FP80);
        }
        else if (isFloat128) {
            type = Type::createPrimitiveType(Kind::FP128);
        } else {
            // Default to 128-bit float if no suffix specified
            DEBUG_LOG("No suffix: defaulting to 128-bit float");
            type = Type::createPrimitiveType(Kind::Double);
        }
    }

    if (!Type::isSameOrCastableTo(rootType, type)) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is compatible with float values\n"
            "2. Check for valid float type casts\n"
            "3. Verify type annotations",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("The specified type is '%s' but value is a float",
                             type->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    } else {
        if (!type->isFloat()) {
            DEBUG_LOG("Casting float to '" + type->toString() + "'.");
            if (type->isNullable()) {
                auto nullable = std::dynamic_pointer_cast<NullableType>(type);
                auto clone = this->clone();
                auto typed = std::dynamic_pointer_cast<TypedStatement>(clone);
                typed->setType(nullable->innerType);
                auto cast = std::make_shared<ASTCast>(clone, type);
                auto castResult = cast->express(scope);
                result = castResult;
                result->setSpan(this->getSpan());
                return result;
            }
            result = castTo(type)->express(scope);
            result->setSpan(this->getSpan());
            return result;
        }
        DEBUG_LOG("Creating an '" + type->toString() + "' float.");
    }

    // Target-specific 16-bit float handling
    #ifdef __ARM_ARCH
        if (type->isFloat(16)) {
            DEBUG_LOG("Creating a 16-bit float (__fp16 for ARM)");
            result = std::make_shared<Float<__fp16>>(static_cast<__fp16>(value));
        }
    #elif defined(__x86_64__) || defined(__i386__)
        if (type->isFloat(16)) {
            DEBUG_LOG("Creating a 16-bit float (_Float16 for x86)");
            result = std::make_shared<Float<_Float16>>(static_cast<_Float16>(value));
        }
    #endif

    if (!result && type->isFloat(32)) {
        DEBUG_LOG("Creating a 32-bit float");
        result = std::make_shared<Float<float>>(static_cast<float>(value));
    }

    if (!result && type->isFloat(64)) {
        DEBUG_LOG("Creating a 64-bit float");
        result = std::make_shared<Float<double>>(static_cast<double>(value));
    }

    if (!result && type->isFloat(80)) {
        DEBUG_LOG("Creating an 80-bit float (X86_FP80)");
        result = std::make_shared<Float<long double>>(static_cast<long double>(value));
    }

    if (!result && type->isFloat(128)) {
        DEBUG_LOG("Creating a 128-bit float (FP128 or PPC_FP128)");
        result = std::make_shared<Float<__float128>>(value);
    }

    if (result) {
        result->setSpan(this->getSpan());
        return result;
    }

    return nullptr;
}

std::shared_ptr<Literal> FloatLiteral::castTo(std::shared_ptr<Type> targetType) const {
    using Kind = Kind;

    switch (targetType->getKind()) {
    case Kind::Half: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<_Float16>(value));
        lit->isFloat16 = true;
        return lit;
    }
    case Kind::Float: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<float>(value));
        lit->isFloat32 = true;
        return lit;
    }
    case Kind::Double: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<double>(value));
        lit->isFloat64 = true;
        return lit;
    }
    case Kind::FP128:
    case Kind::PPC_FP128: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<__float128>(value));
        lit->isFloat128 = true;
        return lit;
    }
    case Kind::X86_FP80: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<long double>(value));
        lit->isFloat80 = true;
        return lit;
    }

    case Kind::Int8:
    case Kind::Int16:
    case Kind::Int32:
    case Kind::Int64: {
        auto val = std::make_shared<IntegerLiteral>(static_cast<int64_t>(value));
        val->setType(targetType);
        val->setSpan(this->getSpan());
        return val;
    }

    case Kind::Char:
    case Kind::Char16:
    case Kind::Char32: {
        auto val = static_cast<char32_t>(static_cast<int64_t>(value));
        return std::make_shared<CharacterLiteral>(val);
    }

    case Kind::Bool:
        return std::make_shared<BoolLiteral>(value != 0.0);

    default:
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify target type '%s' is valid for float casting\n"
            "2. Check for supported cast operations\n"
            "3. Ensure correct type hierarchy",
            targetType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast a float to a '%s'",
                             targetType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
}

// Arbitrary-precision integer (BigInt)
std::shared_ptr<Expression> ASTBigInt::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("Creating a big int " + value);
    unsigned bitWidth = ASTBigInt::determineBitWidth(value);
    auto result = std::make_shared<BigInt>(value, bitWidth);

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Expression> Invalid::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("Creating an invalid");
    auto result = std::make_shared<InvalidExpression>();

    result->setSpan(this->getSpan());
    return result;
}

}
