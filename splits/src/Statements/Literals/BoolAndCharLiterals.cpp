#include "LiteralsInternal.h"

namespace Omniscript {

std::shared_ptr<Expression> BoolLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::shared_ptr<Expression> result;

    if (!type) {
        DEBUG_LOG("Creating a bool false");
        type = Type::createPrimitiveType(Kind::Bool);
        result = std::make_shared<Primitive<bool>>(value);
        result->setSpan(this->getSpan());
        return result;
    }

    auto typeToCastFrom = std::make_shared<Type>(Kind::Bool);

    if (!Type::isSameOrCastableTo(typeToCastFrom, type)) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is compatible with boolean values\n"
            "2. Check for valid boolean type casts\n"
            "3. Verify type annotations",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("The specified type is '%s' but '%s' is a bool",
                             type->toString().c_str(), std::to_string(value).c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    } else {
        if (!type->isBool()) {
            DEBUG_LOG("Casting bool to '" + type->toString() + "'.");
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
        DEBUG_LOG("Creating an '" + type->toString() + "'.");
    }

    result = std::make_shared<Primitive<bool>>(value);

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Literal> BoolLiteral::castTo(std::shared_ptr<Type> targetType) const {
    using Kind = Kind;

    switch (targetType->getKind()) {
    case Kind::Bool:
        return std::make_shared<BoolLiteral>(value);
    case Kind::Int8:
    case Kind::Int16:
    case Kind::Int32:
    case Kind::Int64:
        { auto bl = std::make_shared<IntegerLiteral>(value ? 1 : 0); bl->setSpan(this->getSpan()); return bl; }
    case Kind::Half: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<_Float16>(value ? 1.0f : 0.0f));
        lit->isFloat16 = true;
        return lit;
    }
    case Kind::Float: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<float>(value ? 1.0f : 0.0f));
        lit->isFloat32 = true;
        return lit;
    }
    case Kind::Double: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<double>(value ? 1.0 : 0.0));
        lit->isFloat64 = true;
        return lit;
    }
    case Kind::FP128:
    case Kind::PPC_FP128: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<__float128>(value ? 1.0 : 0.0));
        lit->isFloat128 = true;
        return lit;
    }
    case Kind::X86_FP80: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<long double>(value ? 1.0L : 0.0L));
        lit->isFloat80 = true;
        return lit;
    }
    default:
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify target type '%s' is valid for boolean casting\n"
            "2. Check for supported cast operations\n"
            "3. Ensure correct type hierarchy",
            targetType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast a bool to a '%s'",
                             targetType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
}

std::shared_ptr<Expression> CharacterLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::shared_ptr<Expression> result;

    if (!type) {
        DEBUG_LOG("Creating a char literal");
        type = Type::createPrimitiveType(Kind::Char);
        if (isRawCharUnit(value)) {
            result = std::make_shared<Primitive<char>>(static_cast<char>(value & 0xFF));
        } else {
            auto utf8 = utf32_to_utf8(std::u32string(1, value));
            result = std::make_shared<Primitive<char>>(utf8[0]);
        }
        result->setSpan(this->getSpan());
        return result;
    }

    if (!type->isChar()) {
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
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is compatible with character values\n"
            "2. Check for valid character type casts\n"
            "3. Verify type annotations",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("The specified type is '%s' but '%s' is a char",
                             type->toString().c_str(), std::to_string(static_cast<uint32_t>(value)).c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    } else {
        DEBUG_LOG("Creating a '" + type->toString() + "' value.");
    }

    if (type->isChar(8)) {
        DEBUG_LOG("Creating UTF-8 char");
        if (isRawCharUnit(value)) {
            result = std::make_shared<Primitive<char>>(static_cast<char>(value & 0xFF));
        } else {
            std::string utf8_value = utf32_to_utf8(std::u32string(1, value));
            result = std::make_shared<Primitive<char>>(utf8_value[0]);
        }
    }
    else if (type->isChar(16)) {
        DEBUG_LOG("Creating UTF-16 char");
        if (isRawCharUnit(value)) {
            result = std::make_shared<Primitive<char16_t>>(static_cast<char16_t>(value & 0xFFFF));
        } else {
            std::u16string utf16_value = utf32_to_utf16(std::u32string(1, value));
            result = std::make_shared<Primitive<char16_t>>(utf16_value[0]);
        }
    }
    else if (type->isChar(32)) {
        DEBUG_LOG("Creating UTF-32 char");
        result = std::make_shared<Primitive<char32_t>>(value);
    }

    if (result) {
        result->setSpan(this->getSpan());
        return result;
    }

    return nullptr;
}

std::shared_ptr<Literal> CharacterLiteral::castTo(std::shared_ptr<Type> targetType) const {
    using Kind = Kind;
    std::shared_ptr<Literal> result = nullptr;

    switch (targetType->getKind()) {
    case Kind::Char:
    case Kind::Char16:
    case Kind::Char32:
        result = std::make_shared<CharacterLiteral>(value);
        break;
    case Kind::Int8:
    case Kind::Int16:
    case Kind::Int32:
    case Kind::Int64: {
        auto val = std::make_shared<IntegerLiteral>(static_cast<int64_t>(value));
        val->setType(targetType);
        val->setSpan(this->getSpan());
        result = val;
        break;
    }
    case Kind::Half: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<_Float16>(value));
        lit->isFloat16 = true;
        result = lit;
        break;
    }
    case Kind::Float: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<float>(value));
        lit->isFloat32 = true;
        result = lit;
        break;
    }
    case Kind::Double: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<double>(value));
        lit->isFloat64 = true;
        result = lit;
        break;
    }
    case Kind::FP128:
    case Kind::PPC_FP128: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<__float128>(value));
        lit->isFloat128 = true;
        result = lit;
        break;
    }
    case Kind::X86_FP80: {
        auto lit = std::make_shared<FloatLiteral>(static_cast<long double>(value));
        lit->isFloat80 = true;
        result = lit;
        break;
    }
    case Kind::Bool:
        result = std::make_shared<BoolLiteral>(value != 0);
        break;
    case Kind::String:
    case Kind::Utf8:
    case Kind::Utf16:
    case Kind::Utf32: {
        auto utf32 = std::u32string(1, value);
        auto val = std::make_shared<StringLiteral>(utf32);
        val->setType(targetType);
        result = val;
        break;
    }
    default:
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify target type '%s' is valid for character casting\n"
            "2. Check for supported cast operations\n"
            "3. Ensure correct type hierarchy",
            targetType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast a char to a '%s'",
                             targetType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }

    if (result) {
        result->setSpan(this->getSpan());
    }
    return result;
}

}
