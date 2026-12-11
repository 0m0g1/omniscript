#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/AggregateExpressions.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Semantic/Symboltable.h>

namespace Omniscript {

void ContextAwareStatement::validateAccessiblity(std::string baseTypeName, std::string memberName, SymbolTableType scope) {
    auto aggregateExpr = std::dynamic_pointer_cast<AggregateExpression>(scope->get(baseTypeName));
    if (aggregateExpr) {
        auto structExpr = std::dynamic_pointer_cast<StructExpression>(scope->get(baseTypeName));
        auto classExpr = std::dynamic_pointer_cast<ClassExpression>(scope->get(baseTypeName));
        auto moduleExpr = std::dynamic_pointer_cast<ModuleExpression>(scope->get(baseTypeName));
        
        if (auto type = scope->get(baseTypeName)) {
            DEBUG_LOG("Accessing a member of type '" + type->toString() + "'.");
        }

        std::shared_ptr<MemberExpression> member;

        if (structExpr) {
            // struct members are always public
        } else if (classExpr) {
            member = classExpr->getMember(memberName);
            
            if (!member) {
                std::string availableMembers;
                for (const auto& m : classExpr->members) {
                    availableMembers += " - " + m->getName() + "\n";
                }
                
                std::string suggestion = "To fix this:\n"
                                       "1. Check spelling of '" + memberName + "'\n"
                                       "2. Available members:\n" + availableMembers +
                                       "3. If inherited, check parent class definitions";
                console.reportError(
                    Console::TYPE_ERROR,
                    "Member '" + memberName + "' not found in class '" + baseTypeName + "'",
                    suggestion,
                    getSpan()
                );
                return;
            }
        } else if (moduleExpr) {
            // Silent lookups: getMember() reports its own error on a miss, and we report below.
            // Module functions/variables are registered under their alias-qualified name ("V.vec2"),
            // while structs are registered bare ("Vec2"); findMember accepts both.
            member = moduleExpr->findMember(memberName);
            if (!member) {
                member = moduleExpr->findMember(baseTypeName + "." + memberName);
            }
            
            if (!member) {
                std::string availableMembers;
                for (const auto& m : moduleExpr->members) {
                    availableMembers += " - " + m->getName() + "\n";
                }
                
                std::string suggestion = "To fix this:\n"
                                       "1. Check spelling of '" + memberName + "'\n"
                                       "2. Available members:\n" + availableMembers +
                                       "3. Check if member is exported from module";
                console.reportError(
                    Console::TYPE_ERROR,
                    "Member '" + memberName + "' not found in module '" + baseTypeName + "'",
                    suggestion,
                    getSpan()
                );
                return;
            }
        } else {
            std::string suggestion = "To fix this:\n"
                                   "1. Check if '" + baseTypeName + "' is a class, struct, or module\n"
                                   "2. Verify the type is imported/available\n"
                                   "3. For primitive types, use dot notation only for built-in methods";
            console.reportError(
                Console::TYPE_ERROR,
                "'" + baseTypeName + "' is not a valid aggregate type (class/struct/module)",
                suggestion,
                getSpan()
            );
            return;
        }
    
        if (!structExpr && !member->isPublic() && !containsContext(classExpr ? classExpr->getName() : baseTypeName)) {
            std::string suggestion = "To fix this:\n"
                                   "1. Make member public if appropriate\n"
                                   "2. Add public getter/setter methods\n"
                                   "3. Move code to same context\n"
                                   "4. Consider friend declarations if needed";
            console.reportError(
                Console::TYPE_ERROR,
                "Cannot access private member '" + memberName + "' of " + 
                (classExpr ? "class" : "module") + " '" + baseTypeName + "'",
                suggestion,
                getSpan()
            );
        }
    }
}

std::shared_ptr<Expression> Dereference::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    
    // Pointer expression evaluation
    auto pointerExpr = pointer->express(scope);
    if (!pointerExpr) {
        std::string suggestion = "To resolve this:\n"
                               "1. Check pointer expression validity\n"
                               "2. Verify variable initialization\n"
                               "3. Add debug output before this line";
        console.reportError(
            Console::RUNTIME_ERROR,
            "Invalid pointer expression in dereference operation",
            suggestion,
            getSpan()
        );
        return nullptr;
    }

    // Pointer type verification
    auto pointerType = pointerExpr->getType();
    if (!pointerType) {
        console.reportError(
            Console::TYPE_ERROR,
            "Cannot dereference an expression with no type: " + pointerExpr->toString(),
            "The pointer expression was never given a type; this is an engine bug.",
            getSpan()
        );
        return nullptr;
    }
    if (!pointerType->isPointer()) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Add address-of operator: `&%s`\n"
            "2. Declare as pointer: `%s*`\n"
            "3. Check variable declaration",
            pointer->toString().c_str(),
            pointerType->toString().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Cannot dereference non-pointer type '%s'", pointerType->toString().c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }

    // Member access handling
    // One level only: *(void**) yields void*, not void.
    auto baseType = pointerType->getPointeeType();
    setType(baseType);

    // Plain *ptr (no member) is valid for ANY pointee type: *void_pp = nullptr, *int_p = 5.
    // Only a trailing member requires a user-defined pointee.
    if (!memberName.empty()) {
        auto userType = std::dynamic_pointer_cast<UserDefinedType>(baseType);
        if (!userType) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Check type definition\n"
                                   "2. For built-in types, use direct access\n"
                                   "3. Verify type imports";
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Cannot access members of type '%s'", baseType->toString().c_str()),
                suggestion,
                getSpan()
            );
            return nullptr;
        }

        // Member existence check
        bool memberFound = false;
        for (const auto& param : userType->paramTypes) {
            if (param->getParameterName() == memberName) {
                memberFound = true;
                break;
            }
        }

        if (!memberFound) {
            std::string availableMembers;
            for (const auto& param : userType->paramTypes) {
                availableMembers += " - " + param->getParameterName() + "\n";
            }
        
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check member name spelling\n"
                "2. Available members:\n%s\n"
                "3. Verify inheritance chain",
                availableMembers.c_str()
            );
        
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Member '%s' not found in '%s'", memberName.c_str(), userType->toString().c_str()),
                suggestion,
                getSpan()
            );
            return nullptr;
        }
    }

    // Assignment value handling (evaluated once and reused below)
    std::shared_ptr<Expression> valueExpr;
    if (assignmentValue) {
        extendContextOf(assignmentValue);
        valueExpr = assignmentValue->express(scope);
        if (!valueExpr) {
            std::string suggestion = "To resolve this:\n"
                                   "1. Check right-hand expression\n"
                                   "2. Verify type compatibility\n"
                                   "3. Add debug output for the value";
            console.reportError(
                Console::RUNTIME_ERROR,
                "Invalid assignment value in member access",
                suggestion,
                assignmentValue->getSpan()
            );
            return nullptr;
        }

        if (!Type::isSameOrCastableTo(getType(), valueExpr->getType())) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Check type requirements\n"
                "2. Available conversions:\n"
                " - Explicit cast: `(%s)value`\n"
                " - Conversion method: `value.to_%s()`\n"
                "3. Verify source type implements required traits",
                getType()->toString().c_str(),
                getType()->toString().c_str()
            );
            
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Cannot assign '%s' to '%s'", 
                    valueExpr->getType()->toString().c_str(), 
                    getType()->toString().c_str()),
                suggestion,
                assignmentValue->getSpan()
            );
            return nullptr;
        }
    }

    // Success case
    auto result = std::make_shared<DereferenceExpression>(
        pointerExpr,
        valueExpr,
        getType()
    );

    result->type = type;
    result->setSpan(this->getSpan());
    return result;
}

} // namespace Omniscript