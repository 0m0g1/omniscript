#include "LiteralsInternal.h"

namespace Omniscript {

std::shared_ptr<Expression> ASTCast::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("");

    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            targetType = type;
            if (!type) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify type '%s' is defined in the current scope\n"
                    "2. Check for correct namespace imports\n"
                    "3. Ensure type is declared before use",
                    unresolved->joinedTypeString.c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Type '%s' does not exist in scope '%s'",
                                     unresolved->joinedTypeString.c_str(), scope->getName().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }
    }

    if (type->isFunction()) {
        type = std::make_shared<PointerType>(type);
    }

    // The parser spells the target as written ("Closure*"), but a type declared in an imported module
    // is known to the scope as "I.Closure". Rebind it exactly like a typed `let` does, so the cast
    // expression (type and root type) carries the resolved name and overload matching sees one type.
    rebindUserTypeName(type, scope);
    if (targetType && targetType != type) rebindUserTypeName(targetType, scope);

    if (auto typed = std::dynamic_pointer_cast<TypedStatement>(value)) {
        if (typed->getRootType()) {
            DEBUG_LOG("[Cast] Casting '" + value->toString() + "' a '" + typed->getRootType()->toString() + "' to a '" + targetType->toString() + "'.");
        } else if (typed->getType()) {
            DEBUG_LOG("[Cast] Casting '" + value->toString() + "' a '" + typed->getType()->toString() + "' to a '" + targetType->toString() + "'.");
        } else {
            DEBUG_LOG("[Cast] Casting a '" + value->toString() + "' to a '" + targetType->toString() + "'.");
        }
    } else {
        if (value) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Ensure the value has a defined type\n"
                                   "2. Check for proper variable declaration\n"
                                   "3. Verify type annotations are correct";
            console.reportError(
                Console::TYPE_ERROR,
                "Cannot cast " + value->toString() + " it has no type",
                suggestion,
                getSpan()
            );
        } else {
            std::string suggestion = "To resolve this:\n"
                                   "1. Provide a valid expression to cast\n"
                                   "2. Check for null or undefined values\n"
                                   "3. Add debug output to trace value source";
            console.reportError(
                Console::RUNTIME_ERROR,
                "There is no value to cast",
                suggestion,
                getSpan()
            );
        }
        return nullptr;
    }

    // Rule 3: inside `safe`, no cast to a pointer type from a pointer or an integer. The operand's own span is
    // tried too, in case this node carries none.
    // v50: a cast TO an interface pointer is the interface upcast, allowed inside `safe` (the IR cast checks the
    // promise and still rejects an integer or an unrelated pointer source).
    bool toInterfacePtr = false;
    if (type && type->isPointer()) {
        auto ifaceU = std::dynamic_pointer_cast<UserDefinedType>(type->getPointeeType());
        toInterfacePtr = ifaceU && isInterfaceName(ifaceU->name);
    }
    if (type && type->isPointer() && !toInterfacePtr && (SafeRegions::contains(getSpan()) || SafeRegions::contains(value->getSpan()))) {
        auto fromTyped = std::dynamic_pointer_cast<TypedStatement>(value);
        auto fromT = fromTyped ? fromTyped->getType() : nullptr;
        if (!std::dynamic_pointer_cast<Null>(value) && !std::dynamic_pointer_cast<Nullptr>(value)) {
            console.reportError(Console::TYPE_ERROR,
                "Casting to '" + type->toString() + "' is not allowed inside `safe`",
                "To resolve this:\n1. Use a typed pointer or a generic instead of a cast\n"
                "2. Or move this cast out of the safe block or function",
                getSpan());
            return nullptr;
        }
    }

    extendContextOf(value);

    std::shared_ptr<Expression> result;

    // Literal cast (handles constant folding, primitive -> primitive, etc.)
    if (auto literal = std::dynamic_pointer_cast<Literal>(value)) {
        if (!targetType->isNullable()) {
            auto castedStmt = literal->castTo(targetType);
            if (!castedStmt) return nullptr; // castTo already reported the error
            result = castedStmt->express(scope);
            if (!result) return nullptr;
            result->setSpan(this->getSpan());
            return result;
        }
    }

    // `x as T` where x is a user type with `can as T`: call the hook (same probe as the operator overloads:
    // learn the operand's type on a clone in a temp scope, then lower to a method call on the real operand).
    {
        // An explicit `as` may use either an explicit hook (`can as T`) or an implicit one (`can implicit as T`).
        std::string hookSuffix = castHookSuffix(targetType, false);
        auto tempScope = scope->createChildScope("temp");
        auto valueClone = value->clone();
        extendContextOf(valueClone);
        auto probe = valueClone->express(tempScope);
        if (probe && !hasOperatorMethod(scope, probe->getType(), hookSuffix) &&
            hasOperatorMethod(scope, probe->getType(), castHookSuffix(targetType, true))) {
            hookSuffix = castHookSuffix(targetType, true);
        }
        if (probe && hasOperatorMethod(scope, probe->getType(), hookSuffix)) {
            auto access = std::make_shared<MemberAccess>(value, "operator" + hookSuffix);
            access->setArguments({});
            access->setSpan(getSpan());
            auto call = access->express(scope);
            if (!call) return nullptr;
            if (!Type::isSame(call->getType(), targetType)) {
                console.reportError(Console::TYPE_ERROR,
                    "The conversion 'can as " + targetType->toString() + "' of '" + probe->getType()->toString() +
                    "' returns '" + (call->getType() ? call->getType()->toString() : std::string("?")) +
                    "', not '" + targetType->toString() + "'",
                    "To resolve this:\n1. Make the hook return exactly the type after `as`\n"
                    "2. Or remove the `=> type` part and use the short form `can as T { ... }`",
                    getSpan());
                return nullptr;
            }
            call->setSpan(getSpan());
            return call;
        }
        // No hook: a struct/class VALUE cast to a number used to fall through to a raw CastExpression.
        if (probe && probe->getType() && !probe->getType()->isPointer() && !targetType->isPointer() &&
            std::dynamic_pointer_cast<UserDefinedType>(probe->getType()) &&
            probe->getType()->getKind() != Kind::Enum &&
            (isIntegerKind(targetType->getKind()) || isFloatKind(targetType->getKind()) ||
             targetType->getKind() == Kind::Bool || targetType->getKind() == Kind::Char)) {
            // Show the type the way it is written in source (`int`, `i64`, `char`), not the internal name.
            auto sourceName = [](const std::string& t) {
                static const std::vector<std::pair<std::string, std::string>> names = {
                    {"Int8", "i8"}, {"Int16", "i16"}, {"Int32", "int"}, {"Int64", "i64"},
                    {"UInt8", "u8"}, {"UInt16", "u16"}, {"UInt32", "u32"}, {"UInt64", "u64"},
                    {"Float32", "f32"}, {"Float64", "f64"}, {"Char", "char"}, {"Bool", "bool"}};
                for (const auto& n : names) if (t == n.first) return n.second;
                return t;
            };
            const std::string fromName = probe->getType()->toString();
            const std::string toName = sourceName(targetType->toString());

            // Cascade: no `can as <target>`, but a hook to a numeric type that widens to the target without loss
            // (for example a type with `can as i32` used as `x as f64`). One hook, then one built-in widening.
            // Optional hooks (`can as T?`) are never unwrapped here, and nothing narrows.
            if (isIntegerKind(targetType->getKind()) || isFloatKind(targetType->getKind())) {
                static const Kind candidates[] = { Kind::Int8, Kind::Int16, Kind::Int32, Kind::Int64,
                                                   Kind::UInt8, Kind::UInt16, Kind::UInt32, Kind::UInt64,
                                                   Kind::Float, Kind::Double };
                std::vector<std::shared_ptr<Type>> usable;
                for (Kind c : candidates) {
                    if (!widensLosslessly(c, targetType->getKind())) continue;
                    auto candidateType = Type::createPrimitiveType(c);
                    if (hasOperatorMethod(scope, probe->getType(), castHookSuffix(candidateType, false))) {
                        usable.push_back(candidateType);
                    }
                }
                if (usable.size() > 1) {
                    std::string list;
                    for (const auto& u : usable) list += (list.empty() ? "" : ", ") + sourceName(u->toString());
                    console.reportError(Console::TYPE_ERROR,
                        "Cannot cast '" + fromName + "' to '" + toName + "': more than one conversion could be used (" + list + ")",
                        "To resolve this:\n1. Cast in two steps, for example `(x as " + sourceName(usable.front()->toString()) +
                        ") as " + toName + "`\n2. Or add `" + fromName + " can as " + toName + " { return ...; }`",
                        getSpan());
                    return nullptr;
                }
                if (usable.size() == 1) {
                    auto access = std::make_shared<MemberAccess>(value, "operator" + castHookSuffix(usable.front(), false));
                    access->setArguments({});
                    access->setSpan(getSpan());
                    auto call = access->express(scope);
                    if (!call) return nullptr;
                    if (!Type::isSame(call->getType(), usable.front())) {
                        console.reportError(Console::TYPE_ERROR,
                            "The conversion 'can as " + sourceName(usable.front()->toString()) + "' of '" + fromName +
                            "' does not return '" + sourceName(usable.front()->toString()) + "'",
                            "To resolve this:\n1. Make the hook return exactly the type after `as`", getSpan());
                        return nullptr;
                    }
                    auto widened = std::make_shared<CastExpression>(call, targetType);
                    widened->setSpan(getSpan());
                    return widened;
                }
            }
            // A conversion that can fail (such as text to a number) is declared as `can as T?`.
            const bool hasOptional = hasOperatorMethod(scope, probe->getType(), castHookSuffix(targetType, false) + "?");
            if (hasOptional) {
                console.reportError(Console::TYPE_ERROR,
                    "Cannot cast '" + fromName + "' to '" + toName + "': the result may not be a valid " + toName +
                    ", so '" + fromName + "' converts to '" + toName + "?'",
                    "To resolve this:\n"
                    "1. Cast to the optional type and check it: `let n = x as " + toName + "?;` then `if (n == null) { ... }` and use `n.value`\n"
                    "2. Or give a default in one step: `(x as " + toName + "?).valueOr(0)`\n"
                    "3. Or use the type's own method with a fallback, for example `x.toInt(0)` on a String",
                    getSpan());
                return nullptr;
            }
            console.reportError(Console::TYPE_ERROR,
                "Cannot cast '" + fromName + "' to '" + toName +
                "': no conversion 'can as " + toName + "' is defined for it",
                "To resolve this:\n1. Add `" + fromName + " can as " + toName +
                " { return ...; }` (use `can as " + toName + "?` if the conversion can fail)\n2. Or read a field and cast that instead",
                getSpan());
            return nullptr;
        }
    }

    auto valueResult = value->express(scope);

    // If casting to a nullable type
    if (targetType->isNullable()) {
        // If the result is already null or nullable, just return as NullableExpression
        if (std::dynamic_pointer_cast<NullableExpression>(valueResult)) {
            result = valueResult;
        }
        // If we're casting a null literal (e.g., NullExpression or NullPointerExpression)
        else if (std::dynamic_pointer_cast<NullExpression>(valueResult) ||
                 std::dynamic_pointer_cast<NullPointerExpression>(valueResult)) {
            result = std::make_shared<NullableExpression>();
        }
        // Wrap any expression in a NullableExpression
        else {
            result = std::make_shared<NullableExpression>(valueResult);
        }
    } else {
        // Normal cast expression fallback
        result = std::make_shared<CastExpression>(valueResult, targetType);
    }

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Expression> Nullptr::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            if (!type) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify type '%s' is defined in the current scope\n"
                    "2. Check for correct namespace imports\n"
                    "3. Ensure type is declared before use",
                    unresolved->joinedTypeString.c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Type '%s' does not exist in scope '%s'",
                                     unresolved->joinedTypeString.c_str(), scope->getName().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }
    }
    // NullPointerExpression takes the *pointee* type and wraps it in a pointer itself
    // (see PointerLiteral::express). `type` is the pointer type the nullptr is being
    // coerced to (e.g. `char*` from a parameter), so unwrap it first; otherwise
    // `nullptr` -> `char*` came out as `char**`.
    std::shared_ptr<Type> pointeeType = Type::createPrimitiveType(Kind::Void);
    if (type) {
        pointeeType = type->isPointer() ? type->getPointeeType() : type;
    }

    auto result = make_expression<NullPointerExpression>(pointeeType);

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Expression> Null::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            if (!type) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify type '%s' is defined in the current scope\n"
                    "2. Check for correct namespace imports\n"
                    "3. Ensure type is declared before use",
                    unresolved->joinedTypeString.c_str()
                );
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Type '%s' does not exist in scope '%s'",
                                     unresolved->joinedTypeString.c_str(), scope->getName().c_str()),
                    suggestion,
                    getSpan()
                );
                return nullptr;
            }
        }
    }
    std::shared_ptr<Expression> result;

    if (type && type->isNullable()) {
        auto nullable = std::dynamic_pointer_cast<NullableType>(type);
        auto nullableExpr = std::make_shared<NullableExpression>();
        nullableExpr->type = nullable->innerType ? nullable->innerType : Type::createPrimitiveType(Kind::Void);
        nullableExpr->rootType = nullable->innerType ? nullable->innerType : Type::createPrimitiveType(Kind::Void);
        result = nullableExpr;
    } else {
        result = make_expression<NullExpression>(
            type ? type : Type::createPrimitiveType(Kind::Void));
    }

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Expression> PointerLiteral::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::shared_ptr<Expression> result;

    // Handle null pointer case
    if (address == 0) {
        result = make_expression<NullPointerExpression>(
            type ? type->getPointeeType() : Type::createPrimitiveType(Kind::Void));
    } else {
        // Create raw pointer expression
        auto pointeeType = type ? type->getPointeeType() : Type::createPrimitiveType(Kind::Void);
        auto ptrType = Type::createPointerType(pointeeType, isConst, isVolatile);
        result = make_expression<RawPointerExpression>(address, ptrType);
    }

    result->setSpan(this->getSpan());
    return result;
}

std::shared_ptr<Literal> PointerLiteral::castTo(std::shared_ptr<Type> targetType) const {
    using Kind = Kind;

    // Handle null pointer case
    if (address == 0) {
        return std::make_shared<Nullptr>(targetType);
    }

    // Get current pointee type (defaults to void if unspecified)
    auto currentPointeeType = type ? type->getPointeeType() : Type::createPrimitiveType(Kind::Void);

    // Case 1: Casting to another pointer type
    if (targetType->isPointer()) {
        auto targetPointeeType = targetType->getPointeeType();

        // void* -> T* is always allowed
        if (currentPointeeType->isVoidLike()) {
            return std::make_shared<PointerLiteral>(
                address,
                targetPointeeType);
        }

        // T* -> void* is always allowed
        if (targetPointeeType->isVoidLike()) {
            return std::make_shared<PointerLiteral>(
                address,
                targetPointeeType);
        }

        // Check for compatible pointee types
        if (Type::isSameOrCastableTo(currentPointeeType, targetPointeeType)) {
            return std::make_shared<PointerLiteral>(
                address,
                targetPointeeType);
        }

        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify compatibility between '%s' and '%s'\n"
            "2. Check for valid type conversions\n"
            "3. Consider using an intermediate cast",
            currentPointeeType->toString().c_str(),
            targetPointeeType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Invalid pointer cast from %s* to %s*",
                             currentPointeeType->toString().c_str(), targetPointeeType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    // Case 2: Casting to integer (address as numeric value)
    else if (targetType->isInteger()) {
        return std::make_shared<IntegerLiteral>(static_cast<int64_t>(address));
    }
    // Case 3: Casting to boolean (null check)
    else if (targetType->isBool()) {
        return std::make_shared<BoolLiteral>(address != 0);
    }
    // Case 4: Casting to nullable pointer type
    else if (auto nullable = std::dynamic_pointer_cast<NullableType>(targetType)) {
        if (nullable->innerType->isPointer()) {
            if (address == 0) {
                return std::make_shared<Nullptr>(targetType);
            }

            auto nonNullable = std::make_shared<PointerLiteral>(
                address,
                targetType->getPointeeType());

            // Wrap in nullable container if needed
            return nonNullable;
        }
    }

    std::string suggestion = Console::formatString(
        "To resolve this:\n"
        "1. Verify target type '%s' is valid for pointer casting\n"
        "2. Check for supported cast operations\n"
        "3. Ensure correct type hierarchy",
        targetType->toString().c_str()
    );
    console.reportError(
        Console::TYPE_ERROR,
        Console::formatString("Invalid cast from pointer to %s",
                         targetType->toString().c_str()),
        suggestion,
        getSpan()
    );
    return nullptr;
}

}
