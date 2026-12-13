#include "LiteralsInternal.h"

namespace Omniscript {

std::shared_ptr<Expression> StringLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    std::shared_ptr<Expression> result = nullptr;

    if (!type) {
        DEBUG_LOG("Creating UTF-8 string");
        type = rootType;
        std::string utf8_value = utf32_to_utf8(value);
        result = std::make_shared<StringExpression<std::string>>(utf8_value);
    }
    else if (!type->isPointer()) {
        DEBUG_LOG("Casting char* to '" + type->toString() + "'.");
        // A string *value* type (String / Utf8 / Utf16 / Utf32): the literal already is one. This is what
        // StringLiteral::castTo() produces for these targets, so a literal that was retyped to such a type
        // (by a comparison, a ternary branch, an assignment context...) must express the same way instead of
        // failing with "Cannot cast a char* to a String", which surfaced as "Right operand evaluated to null".
        if (!type->isNullable()) {
            switch (type->getKind()) {
            case Kind::String:
            case Kind::Utf8:
                type = rootType;
                result = std::make_shared<StringExpression<std::string>>(utf32_to_utf8(value));
                break;
            case Kind::Utf16:
                type = Type::createPointerType(Type::createPrimitiveType(Kind::Char16));
                result = std::make_shared<StringExpression<std::u16string>>(utf32_to_utf16(value));
                break;
            case Kind::Utf32:
                type = Type::createPointerType(Type::createPrimitiveType(Kind::Char32));
                result = std::make_shared<StringExpression<std::u32string>>(value);
                break;
            default:
                break;
            }
            if (result) {
                result->setSpan(this->getSpan());
                return result;
            }
        }
        if (type->isNullable()) {
            auto nullable = std::dynamic_pointer_cast<NullableType>(type);
            auto clone = this->clone();
            auto typed = std::dynamic_pointer_cast<TypedStatement>(clone);
            typed->setType(nullable->innerType);
            auto cast = std::make_shared<ASTCast>(clone, type);
            result = cast->express(scope);
            return result;
        }
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is a pointer type for string literals\n"
            "2. Check for valid string type casts\n"
            "3. Verify type annotations",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast a char* to a %s",
                             type->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    else {
        std::shared_ptr<Type> pointeeType = type->getPointeeType();

        if (!Type::isSameOrCastableTo(rootType, type)) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Ensure type '%s' is compatible with string literals\n"
                "2. Check for valid string type casts\n"
                "3. Verify type annotations",
                type->toString().c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("The specified type is '%s' but a UTF-8 string was given",
                                 type->toString().c_str()),
                suggestion,
                getSpan()
            );
            return nullptr;
        } else {
            DEBUG_LOG("Creating a '" + type->toString() + "' string literal.");
        }

        // `u8*` / `i8*` targets: the UTF-8 literal is a `* String`, so express it untyped and cast the
        // result to the requested byte pointer.
        if (pointeeType->getKind() == Kind::UInt8 || pointeeType->getKind() == Kind::Int8) {
            auto clone = this->clone();
            auto typed = std::dynamic_pointer_cast<TypedStatement>(clone);
            typed->setType(nullptr);
            // Not ASTCast: it routes literals through StringLiteral::castTo(), which has no pointer case.
            auto inner = clone->express(scope);
            if (!inner) return nullptr;
            result = std::make_shared<CastExpression>(inner, type);
            result->setSpan(this->getSpan());
            return result;
        }
        if (pointeeType->isString(8) || pointeeType->isChar(8)) {
            DEBUG_LOG("Creating UTF-8 string");
            type = rootType;
            std::string utf8_value = utf32_to_utf8(value);
            result = std::make_shared<StringExpression<std::string>>(utf8_value);
            // `let p: char* = "..."`: the expression itself is typed `* Utf8`, whose element is wider than one
            // byte, and a local takes that type, so `p[i]` read 4 bytes (BUG: head[0] gave "#ver"). Give the
            // result the requested `char*` type, as the u8*/i8* branch above does.
            if (pointeeType->isChar(8)) {
                auto bytes = std::make_shared<CastExpression>(result, type);
                bytes->setSpan(this->getSpan());
                result = bytes;
            }
        }
        else if (pointeeType->isString(16) || pointeeType->isChar(16)) {
            DEBUG_LOG("Creating UTF-16 string");
            auto char16Type = Type::createPrimitiveType(Kind::Char16);
            auto string16Type = Type::createPointerType(char16Type);
            type = string16Type;
            std::u16string utf16_value = utf32_to_utf16(value);
            result = std::make_shared<StringExpression<std::u16string>>(utf16_value);
        }
        else if (pointeeType->isString(32) || pointeeType->isChar(32)) {
            DEBUG_LOG("Creating UTF-32 string");
            auto char32Type = Type::createPrimitiveType(Kind::Char32);
            auto string32Type = Type::createPointerType(char32Type);
            type = string32Type;
            result = std::make_shared<StringExpression<std::u32string>>(value);
        }
        if (!result) {
            console.reportError(
                Console::TYPE_ERROR,
                "Cannot use a string literal as '" + type->toString() + "'",
                "To resolve this:\n1. Use a char*, u8* or i8* target\n2. Cast the literal explicitly",
                getSpan()
            );
            return nullptr;
        }
    }

    if (result) {
        result->setSpan(this->getSpan());
    }
    return result;
}

std::shared_ptr<Literal> StringLiteral::castTo(std::shared_ptr<Type> targetType) const {
    using Kind = Kind;
    std::shared_ptr<Literal> result = nullptr;

    switch (targetType->getKind()) {
    case Kind::String:
    case Kind::Utf8:
    case Kind::Utf16:
    case Kind::Utf32:
        result = std::make_shared<StringLiteral>(value);
        break;
    case Kind::Char:
    case Kind::Char16:
    case Kind::Char32: {
        if (!value.empty()) {
            auto val = std::make_shared<CharacterLiteral>(value[0]);
            val->setType(targetType);
            result = val;
        } else {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure the string is not empty\n"
                                   "2. Check for valid character extraction\n"
                                   "3. Verify string initialization";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Cannot cast an empty string to a character type",
                suggestion,
                getSpan()
            );
        }
        break;
    }
    case Kind::Bool:
        result = std::make_shared<BoolLiteral>(!value.empty());
        break;
    default:
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify target type '%s' is valid for string casting\n"
            "2. Check for supported cast operations\n"
            "3. Ensure correct type hierarchy",
            targetType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot cast a char* to a '%s'",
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

std::shared_ptr<Expression> StringTemplateStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::vector<StringTemplateExpression::Part> out;
    for (const auto& part : parts) {
        if (auto lit = std::dynamic_pointer_cast<StringLiteral>(part)) {
            StringTemplateExpression::Part p;
            p.isText = true;
            p.text = utf32_to_utf8(lit->value);
            out.push_back(p);
            continue;
        }
        auto e = part->express(scope);
        if (!e) {
            return nullptr;   // the embedded expression already reported its error
        }

        // A `String` value (for example what Console.input returns): interpolate its text, as `${s.cstr()}` would.
        {
            std::shared_ptr<Type> partType = e->getType();
            if (!partType) {
                if (auto typed = std::dynamic_pointer_cast<TypedStatement>(part)) partType = typed->getType();
            }
            if (partType && !partType->isPointer()) {
                if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(partType)) {
                    for (const std::string& n : { udt->name, canonicalTypeName(udt->name) }) {
                        const std::string method = n + ".cstr";
                        if (scope->get(method) || !scope->getOverloads(method).empty()) {
                            auto access = std::make_shared<MemberAccess>(part, "cstr");
                            access->setArguments({});
                            access->setSpan(getSpan());
                            auto call = access->express(scope);
                            if (!call) return nullptr;
                            e = call;
                            break;
                        }
                    }
                }
            }
        }
        StringTemplateExpression::Part p;
        p.expr = e;
        out.push_back(p);
    }

    auto result = std::make_shared<StringTemplateExpression>(out);
    result->setSpan(getSpan());
    return result;
}

}
