#include "LiteralsInternal.h"

namespace Omniscript {

std::shared_ptr<Expression> Array::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("[Array] Creating an array");
    std::shared_ptr<Expression> result = nullptr;

    if (!type) {
        DEBUG_LOG("[Array] The array has no explicit type. Inferring...");

        std::vector<std::shared_ptr<Expression>> values;
        std::vector<std::shared_ptr<Type>> seenTypes;

        for (const auto& expr : initialValues) {
            auto val = expr->express(scope);
            if (!val) continue;
            values.push_back(val);
            seenTypes.push_back(val->getType());
        }

        if (values.empty()) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure the array initializer contains valid expressions\n"
                                   "2. Check for proper expression definitions\n"
                                   "3. Add debug output to trace initializer values";
            console.reportError(
                Console::TYPE_ERROR,
                "Cannot infer array type from empty initializer",
                suggestion,
                getSpan()
            );
            return nullptr;
        }

        // Find best common type
        std::shared_ptr<Type> bestType = seenTypes[0];
        for (size_t i = 1; i < seenTypes.size(); ++i) {
            auto& currentType = seenTypes[i];
            if (Type::isSame(bestType, currentType)) {
                continue;
            }
            if (Type::isSameOrCastableTo(currentType, bestType)) {
                continue;
            } else if (Type::isSameOrCastableTo(bestType, currentType)) {
                bestType = currentType;
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Ensure types '%s' and '%s' are compatible\n"
                    "2. Check for valid type conversions\n"
                    "3. Consider explicit type casting",
                    bestType->toString().c_str(), currentType->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Cannot infer a common array type between '%s' and '%s'",
                                     bestType->toString().c_str(), currentType->toString().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }

        // Cast all mismatches
        std::vector<std::shared_ptr<Expression>> castedValues;
        for (const auto& val : values) {
            auto valType = val->getType();
            if (Type::isSame(valType, bestType)) {
                castedValues.push_back(val);
            } else if (Type::isSameOrCastableTo(valType, bestType)) {
                castedValues.push_back(std::make_shared<CastExpression>(val, bestType));
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Ensure element type '%s' can be cast to '%s'\n"
                    "2. Check for valid type conversions\n"
                    "3. Verify array element types",
                    valType->toString().c_str(), bestType->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Cannot cast array element of type '%s' to inferred type '%s'",
                                     valType->toString().c_str(), bestType->toString().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }

        auto arrayType = Type::createFixedArrayType(bestType, castedValues.size());
        setType(arrayType);
        setRootType(arrayType);

        result = std::make_shared<FixedArrayExpression>(castedValues, bestType);
    }
    else if (type->isArray()) {
        DEBUG_LOG("[Array] The array has a declared type: '" + type->toString() + "'");
        DEBUG_LOG("[Array] Creating a fixed array with declared element type");

        std::vector<std::shared_ptr<Expression>> values;
        // Use the virtual getElementType()/FixedArrayType::size: the element type and size live on
        // ArrayType/FixedArrayType, and the base Type's elementType/fixedSize fields are never set
        // for them (they were null/0 here, which produced "Null type in cast check").
        auto expectedElementType = type->getElementType();
        size_t expectedSize = type->fixedSize;
        if (auto fixedArray = std::dynamic_pointer_cast<FixedArrayType>(type)) {
            expectedSize = fixedArray->size;
        }
        if (!expectedElementType) {
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("The array's declared type '%s' has no element type",
                                 type->toString().c_str()),
                "Check the array type declaration",
                getSpan()
            );
            return nullptr;
        }
        size_t n = 0;

        for (const auto& expr : initialValues) {
            std::shared_ptr<Expression> val;

            if (auto typed = std::dynamic_pointer_cast<TypedStatement>(expr)) {
                if (!typed->getType()) typed->setType(expectedElementType);
            }

            val = expr->express(scope);
            if (!val) continue;

            auto actualType = val->getType();
            if (Type::isSame(actualType, expectedElementType)) {
                values.push_back(val);
            } else if (Type::isSameOrCastableTo(actualType, expectedElementType)) {
                values.push_back(std::make_shared<CastExpression>(val, expectedElementType));
            } else {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Ensure element type '%s' matches or is castable to '%s'\n"
                    "2. Check for valid type conversions\n"
                    "3. Verify array element types",
                    actualType->toString().c_str(), expectedElementType->toString().c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Element %s has type '%s' but expected '%s'",
                                     std::to_string(n).c_str(), actualType->toString().c_str(),
                                     expectedElementType->toString().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }

            n++;
        }

        if (n != expectedSize) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Ensure array has exactly %s elements\n"
                "2. Check array initializer syntax\n"
                "3. Verify array size declaration",
                std::to_string(expectedSize).c_str()
            );
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Array expects '%s' elements or less but got '%s' instead",
                                 std::to_string(expectedSize).c_str(), std::to_string(n).c_str()),
                suggestion,
                getSpan()
            );
            return nullptr;
        }

        result = std::make_shared<FixedArrayExpression>(values, expectedElementType);
    }
    else if (type->isDynamicArray()) {
        DEBUG_LOG("[Array] Creating a dynamic Array");
        // TODO: Implement
        return nullptr;
    }
    else if (type->isHeterogeneousArray()) {
        DEBUG_LOG("[Array] Creating a heterogeneous Array");
        // TODO: Implement
        return nullptr;
    }
    else {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Ensure type '%s' is a valid array type\n"
            "2. Check for correct array type declaration\n"
            "3. Verify type compatibility",
            type->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("The array has an invalid declared type: '%s'",
                             type->toString().c_str()),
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

std::shared_ptr<Literal> Array::castTo(std::shared_ptr<Type> targetType) const {
    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Verify target type '%s' is valid for array casting\n"
        "2. Check for supported array cast operations\n"
        "3. Ensure correct type hierarchy",
        targetType->toString().c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("Cannot cast array to type '%s'",
                         targetType->toString().c_str()),
        suggestion,
        getSpan()
    );
    return nullptr;
}

}
