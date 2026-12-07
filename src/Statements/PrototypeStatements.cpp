#include <unordered_set>
#include <typeinfo>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Statements/StructConstructorStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core.h>
#include <omniscript/Semantic/GenericInstantiator.h>
#include <omniscript/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Symboltable.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/EntityExpressions.h>   // EnumExpression
#include <omniscript/Expressions/BlockExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Expressions/CallableExpression.h>
#include <omniscript/Expressions/FunctionExpression.h>
#include <omniscript/Expressions/FunctionInputExpression.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

namespace Omniscript {

// A `closure(T) => R` value is a { code, env } pair whose env points into the creator's stack frame, so it
// cannot be stored in a field that outlives that frame. `fn(T) => R` fields (plain function pointers) are fine.
static bool rejectClosureField(const std::shared_ptr<Expression>& fieldExpr, const std::string& owner,
                               const std::string& fieldName, const FileSpan& span) {
    if (!fieldExpr || !fieldExpr->getType()) return false;
    auto ft = std::dynamic_pointer_cast<FunctionType>(fieldExpr->getType());
    if (!ft || !ft->isClosure) return false;
    console.reportError(
        Console::TYPE_ERROR,
        "Field '" + fieldName + "' of '" + owner + "' cannot have a closure type",
        "A closure holds a pointer into the stack frame that created it, so it cannot be stored in a field.\n"
        "To resolve this:\n"
        "1. Declare the field as a plain function type: fn(...) => ...\n"
        "2. Or pass the closure as a function argument instead of storing it",
        span);
    return true;
}

std::shared_ptr<Expression> ParameterStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("[Parameter] Creating parameter '" + name + "' of kind " + (type ? type->toString() : "undefined"));
    
    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            if (!type) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify type '%s' is defined in scope '%s'\n"
                    "2. Check for correct namespace imports\n"
                    "3. Ensure type is declared before use",
                    unresolved->joinedTypeString.c_str(), scope->getName().c_str()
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

    // `f(o: Op)` where Op is an enum: an enum is an alias of its integer type (same rule as `let o: Op`).
    if (type && !type->isPointer() && !type->isReference()) {
        DEBUG_LOG("[Parameter] Enum check for '" + name + "': getName='" + type->getName() + "' toString='" + type->toString() + "'");
        if (auto enumExpr = std::dynamic_pointer_cast<EnumExpression>(scope->get(type->getName()))) {
            if (enumExpr->underlyingType) {
                type = enumExpr->underlyingType;
                rootType = type;
            }
        }
    }

    std::shared_ptr<Expression> result;
    bool isValidDefaultValue = true;

    if (defaultValue) {
        auto typed = std::dynamic_pointer_cast<TypedStatement>(defaultValue);
        if (typed) {
            if (typed->getRootType()) {
                if (typed->getRootType()->isInvalid()) {
                    auto resultType = typed->clone()->express(scope)->getType();
                    isValidDefaultValue = !resultType->isInvalid();
                } else {
                    isValidDefaultValue = true;
                }
            } else if (typed->getType()) {
                if (typed->getType()->isInvalid()) {
                    auto resultType = typed->clone()->express(scope)->getType();
                    isValidDefaultValue = !resultType->isInvalid();
                } else {
                    isValidDefaultValue = true;
                }
            } else {
                auto clone = typed->clone();
                auto result = clone->express(scope);
                if (!result) {
                    return nullptr; // the default value already reported its own error
                }
                auto resultType = result->getType();
                // setType(resultType);
                isValidDefaultValue = true;
                // Previously: console.error("The the default value " + defaultValue->toString() + " of parameter '" + name + "' has no type.");
                if (!resultType) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Ensure default value '%s' has a defined type\n"
                        "2. Check for proper type annotations\n"
                        "3. Verify expression initialization",
                        defaultValue->toString().c_str()
                    );
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("The default value '%s' of parameter '%s' has no type",
                                         defaultValue->toString().c_str(), name.c_str()),
                        suggestion,
                        defaultValue->getSpan()
                    );
                }
            }
        } else {
            isValidDefaultValue = false;
        }
    } else {
        isValidDefaultValue = false;
    }

    // DIAGNOSTIC (remove after investigating lost field defaults): shows which branch each field takes.
    DEBUG_LOG(std::string("[DefaultsProbe] field '") + name + "' hasDefault=" + (defaultValue ? "yes" : "no") +
              " class=" + (defaultValue ? typeid(*defaultValue).name() : "none") +
              " typed=" + (std::dynamic_pointer_cast<TypedStatement>(defaultValue) ? "yes" : "no") +
              " valid=" + (isValidDefaultValue ? "yes" : "no"));

    if (isValidDefaultValue) {
        DEBUG_LOG("The default value is " + defaultValue->toString());
        extendContextOf(defaultValue);
        if (auto typed = std::dynamic_pointer_cast<TypedStatement>(defaultValue)) {
            if (!type) {
                if (!typed->getType()) {
                    result = defaultValue->express(scope);
                    type = result->getType();
                } else {
                    type = typed->getType();
                    result = defaultValue->express(scope);
                }
                DEBUG_LOG("The inferred type is " + type->toString());
            } else {
                typed->setType(type);
                result = defaultValue->express(scope);
            }
        } else {
            // Not a TypedStatement — just evaluate it
            result = defaultValue->express(scope);
        }
    } else {
        // No default value — use null expression based on type
        if (!type) {
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Parameter '%s' has neither a type nor a default value", name.c_str()),
                "To resolve this:\n"
                "1. Add a type annotation to the parameter\n"
                "2. Or give it a default value so the type can be inferred",
                getSpan()
            );
            return nullptr;
        }
        if (type->isPointer()) {
            // NullPointerExpression wraps its argument in a pointer itself, so give it the
            // pointee; passing the pointer type produced '* * T'.
            // Strip exactly ONE level: getBasePointeeType() strips them all, which turned
            // `argv: char**` into `char*` and made `argv[1]` a Char.
            auto pointee = type->getPointeeType();
            result = std::make_shared<NullPointerExpression>(pointee ? pointee : type->getBasePointeeType());
        } else {
            result = std::make_shared<NullExpression>(type);
        }
    }

    // DIAGNOSTIC (remove with the one above): what expression the field ended up with.
    DEBUG_LOG(std::string("[DefaultsProbe] field '") + name + "' result class=" + typeid(*result).name() +
              " value=" + result->toString());

    if (result->getType()) {
        DEBUG_LOG("[Parameter] Created value for parameter '" + name + "' which is of type '" + result->getType()->toString() + "'.");
        if (!type || type->isInvalid()) {
            type = result->getType();
        }
    } else {
        DEBUG_LOG("[Parameter] Created value for parameter '" + name + "' which is '" + result->toString() + "'.");
    }
    
    if (isConstant) {
        scope->setConstant(name, result);
    } else {
        scope->set(name, result);
    }
    
    DEBUG_LOG("[Parameter] Stored parameter '" + name + "' in scope '" + scope->getName() + "'.");
    
    auto param = std::make_shared<FunctionInputExpression>(name, type, result, isConstant);
    type = param->type;
    param->isVariadic = isVariadic;
    param->setSpan(this->getSpan());
    return param;
}

std::shared_ptr<Expression> ArgumentStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    if (type && type->isUnresolved()) {
        if (auto unresolved = std::dynamic_pointer_cast<UnresolvedType>(type)) {
            type = scope->getType(unresolved->joinedTypeString);
            rootType = type;
            if (!type) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify type '%s' is defined in scope '%s'\n"
                    "2. Check for correct namespace imports\n"
                    "3. Ensure type is declared before use",
                    unresolved->joinedTypeString.c_str(), scope->getName().c_str()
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
    DEBUG_LOG("[Argument] Creating argument " + name);
    extendContextOf(value);
    std::shared_ptr<Expression> result;
    if (auto typed = std::dynamic_pointer_cast<TypedStatement>(value)) {
        if (type) {
            typed->setType(type);
            result = value->express(scope);
        } else {
            result = value->express(scope);
            setType(typed->getType());
        }
    }
    DEBUG_LOG("[Argument] The value for argument '" + name + "' is " + result->toString());
    auto arg = std::make_shared<FunctionInputExpression>(name, type, result);
    arg->setSpan(this->getSpan());
    return arg;
}

std::shared_ptr<Statement> ParameterStatement::getDefaultValue() {
    return defaultValue;
}

std::shared_ptr<Expression> ClassMember::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    return nullptr;
}

std::shared_ptr<Expression> ConstructStructPrototype::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("[ConstructStructPrototype] Constructing a struct " + name + " expression");

    // `struct List<T> {...}` is a template: remember it and emit nothing. Concrete instances
    // are created by GenericInstantiator::ensureInstance when `List<i64>` is first used.
    if (isGeneric()) {
        GenericInstantiator::registerTemplate(name, body, getTypeParams(), scope);
        return std::make_shared<BlockExpression>(std::vector<std::shared_ptr<Expression>>{});
    }

    std::vector<std::shared_ptr<Expression>> fields;
    std::vector<std::shared_ptr<Expression>> methods;
    std::vector<std::shared_ptr<FunctionDeclaration>> methodDeclr;
    std::vector<std::shared_ptr<Type>> fieldTypes;
    std::vector<std::string> fieldNames;
    std::vector<std::shared_ptr<Expression>> fieldDefaultExprs;   // per field, null = no default

    SymbolTableType localScope = scope->createChildScope(name);

    for (const auto& field : body) {
        if (auto paramDecl = std::dynamic_pointer_cast<ParameterStatement>(field)) {
            std::string fieldName = paramDecl->getName();
            fieldNames.push_back(fieldName);

            // Every declared field is a struct member, with or without a default value
            // (a field without one gets a null value of its declared type).
            {
                
                if (paramDecl->getType()) {
                    DEBUG_LOG("Parameter '" + fieldName + "' has type " + paramDecl->getType()->toString());
                }

                std::shared_ptr<Expression> fieldExpr = paramDecl->express(localScope);
                if (!fieldExpr) {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Verify field '%s' is correctly defined\n"
                        "2. Check field type and default value\n"
                        "3. Add debug output for field expression",
                        fieldName.c_str()
                    );
                    console.reportError(
                        Console::RUNTIME_ERROR,
                        Console::formatString("Failed to evaluate field '%s' in struct '%s'",
                                         fieldName.c_str(), name.c_str()),
                        suggestion,
                        paramDecl->getSpan()
                    );
                    return nullptr;
                }
    
                if (rejectClosureField(fieldExpr, name, fieldName, paramDecl->getSpan().start.line > 0 ? paramDecl->getSpan() : getSpan())) return nullptr;
                fields.push_back(fieldExpr);
                fieldDefaultExprs.push_back(paramDecl->getDefaultValue() ? paramDecl->getDefaultValue()->express(localScope) : nullptr);
                fieldExpr->getType()->parameterName = fieldName;
                fieldTypes.push_back(fieldExpr->getType());
                DEBUG_LOG("Parameter '" + fieldName + "' has type " + fieldExpr->getType()->toString());
            }

        } else {
            if (auto method = std::dynamic_pointer_cast<FunctionDeclaration>(field)) {
                methodDeclr.push_back(method);
            } else {
                std::string suggestion = "To resolve this:\n"
                                       "1. Ensure struct body contains only fields or methods\n"
                                       "2. Check for valid struct member declarations\n"
                                       "3. Verify syntax of struct body";
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    "Skipping non-method and non-field declaration in struct body",
                    suggestion,
                    field->getSpan()
                );
            }
        }
    }

    auto structType = Type::createUserDefinedType(name, Kind::Struct, fieldTypes);
    scope->addType(name, structType);
    {
        std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>>& typeFieldDefaultExprs();
        typeFieldDefaultExprs()[name] = fieldDefaultExprs;
    }

    {
        auto root = scope->getRoot();
        if (root && root != scope) {
            root->addType(name, structType);
        }
    }
    
    setType(structType);
    setRootType(structType);

    // One shared pointer type for every method's 'this' (don't create it per use)
    auto thisPtrType = Type::createPointerType(structType);
    auto hasThisParam = [](const std::shared_ptr<FunctionDeclaration>& fn) {
        if (fn->parameters.empty()) return false;
        auto first = std::dynamic_pointer_cast<ParameterStatement>(fn->parameters.front());
        return first && first->getName() == "this";
    };

    // Phase 1: Register all methods (e.g., for mutual recursion or early references)
    for (const auto& field : methodDeclr) {
        if (!hasThisParam(field)) {
            auto thisParam = std::make_shared<ParameterStatement>("this");
            thisParam->setType(thisPtrType);
            field->parameters.insert(field->parameters.begin(), std::dynamic_pointer_cast<Statement>(thisParam));
        }
        field->registerInScope(scope);
    }

    // Module-qualified struct ("Str.String"): also expose the bare "String" type and the bare
    // "String.<method>" names. Method bodies are written with the bare type name
    // (`let r: String; r.append(x)`), and only signatures get renamed by reinterprateStatement.
    // Must run after Phase 1 (overloads exist) and before Phase 2 (bodies are compiled).
    {
        const auto dot = name.rfind('.');
        if (dot != std::string::npos) {
            const std::string bare = name.substr(dot + 1);
            scope->addType(bare, structType);

            std::unordered_set<std::string> seen;
            for (const auto& fn : methodDeclr) {
                const std::string full = fn->getName();                 // "Str.String.append"
                if (full.rfind(name + ".", 0) != 0) continue;
                if (!seen.insert(full).second) continue;
                const std::string alias = bare + full.substr(name.size()); // "String.append"
                for (const auto& ov : scope->getOverloads(full)) {
                    scope->addOverloadable(alias, ov, true);
                }
            }
        }
    }

    // 🧱 Construct the StructExpression as a Callable
    auto structExpr = std::make_shared<StructExpression>(
        getName(),
        getName(),
        fields,
        fieldNames,
        /* isVarArg */ false
    );

    scope->set(getName(), structExpr);
    structExpr->setSpan(this->getSpan());

    // Phase 2: Compile methods and build method expressions
    for (const auto& field : methodDeclr) {
        // 'this' was already inserted in Phase 1; only add it if registerInScope dropped it
        if (!hasThisParam(field)) {
            auto thisParam = std::make_shared<ParameterStatement>("this");
            thisParam->setType(thisPtrType);
            field->parameters.insert(field->parameters.begin(), std::dynamic_pointer_cast<Statement>(thisParam));
        }

        // Compile the method to an expression (LLVM function pointer, etc.)
        std::shared_ptr<Expression> method = field->express(scope);
        if (!method) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Verify method in struct '%s' is correctly defined\n"
                "2. Check method body and parameters\n"
                "3. Add debug output for method compilation",
                name.c_str()
            );
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to compile method in struct '%s'",
                                 name.c_str()),
                suggestion,
                field->getSpan()
            );
            return nullptr;
        }
        methods.push_back(method);
    }
    
    std::vector<std::shared_ptr<Expression>> stmts = {structExpr};

    for (const auto& method : methods) {
        stmts.push_back(method);
    }
    
    auto block = std::make_shared<BlockExpression>(stmts);
    block->setSpan(this->getSpan());

    return block;
}

std::shared_ptr<Expression> ConstructClassPrototype::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG();
    DEBUG_LOG("[ConstructClassPrototype] Constructing a class '" + getName() + "'.");

    std::vector<std::shared_ptr<Expression>> fields;
    std::vector<std::shared_ptr<Expression>> fieldDefaultExprs;   // per field, null = no default

    std::vector<std::shared_ptr<FunctionExpression>> constructors;
    std::shared_ptr<FunctionExpression> destructor = nullptr;

    // Step 2: Create class type
    auto classType = std::dynamic_pointer_cast<UserDefinedType>(Type::createUserDefinedType(name, Kind::Class));
    scope->addType(name, classType);
    DEBUG_LOG("Added class type '" + name + "' to the scope");

    auto structExpr = std::make_shared<StructExpression>(
        name,
        name
    );

    auto classExpr = std::make_shared<ClassExpression>(name, structExpr);
    scope->set(name, classExpr);

    classExpr->type = classType;
    structExpr->type = classType;

    SymbolTableType localScope = scope->createChildScope(name);

    // Step 1: Process parameters (fields)
    for (const auto& member : body) {
        if (auto method = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            continue;
        }
        auto param = std::make_shared<ParameterStatement>(
            member->getName(),
            member->getDefaultValue(),
            false
        );
        if (member->getType()) {
            param->setType(member->getType());
        }
        std::string fieldName = param->getName();
        structExpr->elementNames.push_back(fieldName);

        std::shared_ptr<Expression> fieldExpr = param->express(localScope);
        if (!fieldExpr) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Verify field '%s' in class '%s' is correctly defined\n"
                "2. Check field type and default value\n"
                "3. Add debug output for field expression",
                fieldName.c_str(), name.c_str()
            );
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to evaluate field '%s' in class '%s'",
                                 fieldName.c_str(), name.c_str()),
                suggestion,
                param->getSpan()
            );
            return nullptr;
        }
        if (rejectClosureField(fieldExpr, name, fieldName, param->getSpan().start.line > 0 ? param->getSpan() : getSpan())) return nullptr;
        fields.push_back(fieldExpr);
        fieldDefaultExprs.push_back(member->getDefaultValue() ? member->getDefaultValue()->express(localScope) : nullptr);
        fieldExpr->getType()->parameterName = fieldName;
        classType->paramTypes.push_back(fieldExpr->getType());
        structExpr->parameters.push_back(fieldExpr);

        auto classMemberExpr = std::make_shared<ClassMemberExpression>(
            member->getName(),
            fieldExpr,
            member->getModifiers()
        );

        classExpr->members.push_back(classMemberExpr);
    }

    {
        std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>>& typeFieldDefaultExprs();
        typeFieldDefaultExprs()[name] = fieldDefaultExprs;
    }

    // Step 3: Process methods (functions, constructor, destructor)
    // Step 3.1: Register all methods (including constructor and destructor) in the current scope
    for (const auto& member : body) {
        if (auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            // Add implicit 'this' parameter before registration
            auto thisParam = std::make_shared<ParameterStatement>("this");
            thisParam->setType(Type::createPointerType(classType));
            func->parameters.insert(func->parameters.begin(), std::dynamic_pointer_cast<Statement>(thisParam));

            func->registerInScope(scope); // Register prototype in the current scope
        }
    }

    // Step 3.2: Compile method bodies and build expressions
    for (const auto& member : body) {
        if (auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            auto funcName = func->getName();

            func->compileBody(scope); // Compile function body into expressions

            auto methodExpr = func->express(scope); // Retrieve compiled function expression
            if (!methodExpr) {
                std::string suggestion = Console::formatString(
                    "To resolve this:\n"
                    "1. Verify method '%s' in class '%s' is correctly defined\n"
                    "2. Check method body and parameters\n"
                    "3. Add debug output for method compilation",
                    funcName.c_str(), name.c_str()
                );
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Failed to generate function expression for: '%s'",
                                     funcName.c_str()),
                    suggestion,
                    func->getSpan()
                );
                continue;
            }

            DEBUG_LOG("Is " + funcName + " = " + name + ".constructor?");
            if (funcName == name + ".constructor") {
                auto ctorExpr = std::dynamic_pointer_cast<FunctionExpression>(methodExpr);
                classExpr->constructors.push_back(ctorExpr);
            } else if (funcName == name + ".destructor") {
                auto dtorExpr = std::dynamic_pointer_cast<FunctionExpression>(methodExpr);
                classExpr->destructor = dtorExpr;
            }

            // Wrap method expression into a class member
            auto classMemberExpr = std::make_shared<ClassMemberExpression>(
                member->getName(),
                methodExpr,
                member->getModifiers()
            );

            structExpr->parameters.push_back(methodExpr);       // Add to internal structure
            classExpr->members.push_back(classMemberExpr);      // Add to class definition
        }
    }

    classExpr->parameters = structExpr->parameters;
    classExpr->setSpan(this->getSpan());
    return classExpr;
}
 
std::shared_ptr<Expression> ObjectConstructorStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG("Constructing '" + instanceName + "' of type '" + objectType + "'.");
    
    if (!scope->getType(objectType)) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify type '%s' is defined in scope '%s'\n"
            "2. Check for correct namespace imports\n"
            "3. Ensure type is declared before use",
            objectType.c_str(), scope->getName().c_str()
        );
        console.reportError(
            Console::TYPE_ERROR,
            Console::formatString("Object type '%s' was not found in the scope",
                             objectType.c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    
    type = scope->getType(objectType);
    
    // Always create instance with default values first (empty args)
    std::vector<std::shared_ptr<Statement>> emptyArgs = {};
    auto constructorCall = std::make_shared<Call>(objectType, emptyArgs);
    auto call = std::dynamic_pointer_cast<CallExpression>(constructorCall->express(scope));
    
    if (!call) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Verify type '%s' has a valid default constructor\n"
            "2. Check constructor accessibility\n"
            "3. Add debug output for constructor call",
            objectType.c_str()
        );
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Failed to create instance of '%s'",
                             objectType.c_str()),
            suggestion,
            getSpan()
        );
        return nullptr;
    }
    
    // In ObjectConstructorStatement::express()
    std::string actualInstanceName = instanceName;
    if (actualInstanceName.empty()) {
        // Generate a unique name for anonymous instances
        static int anonymousCounter = 0;
        actualInstanceName = "__anonymous_" + objectType + "_" + std::to_string(anonymousCounter++);
    }

    // Struct literal `T{ field: value, ... }` / positional `T{ a, b }` / `new T(a, b)` on a type WITHOUT a
    // constructor: the arguments initialise the fields. (Before, they were silently dropped, so every field
    // kept its default value.) With a constructor the arguments go to it instead, below.
    std::vector<std::shared_ptr<MemberExpression>> instanceMembers = call->members;
    // A class always has a constructor (the parser inserts an empty one), so "no constructor" is not the test:
    // the arguments initialise the fields (`C { n: 1 }`) when no constructor takes that many arguments
    // (K18, Y06: they used to be handed to the empty default constructor -> "Unused named argument 'n'").
    bool ctorAcceptsArgs = false;
    for (const auto& o : scope->getOverloads(objectType + ".constructor")) {
        auto fe = std::dynamic_pointer_cast<FunctionExpression>(o);
        if (!fe) { ctorAcceptsArgs = true; continue; }
        if (fe->cloneParameters().size() == constructorArgs.size() + 1) { ctorAcceptsArgs = true; break; }   // +1 = `this`
    }
    const bool literalInit = !constructorArgs.empty() && !ctorAcceptsArgs;
    if (literalInit) {
        // Shallow copies: the default members may be shared with the struct definition, and we replace values.
        for (auto& m : instanceMembers) {
            if (m) {
                m = std::make_shared<MemberExpression>(m->getName(), m->getType(), m->value, m->modifiers);
            }
        }

        auto fieldMatches = [](const std::shared_ptr<MemberExpression>& m, const std::string& fieldName) {
            if (m->getName() == fieldName) return true;
            return m->getType() && m->getType()->getParameterName() == fieldName;
        };

        size_t positional = 0;
        for (const auto& arg : constructorArgs) {
            std::shared_ptr<Statement> valueStmt = arg;
            std::string fieldName;
            if (auto named = std::dynamic_pointer_cast<ArgumentStatement>(arg)) {
                fieldName = named->name;
                valueStmt = named->value;
            }

            std::shared_ptr<MemberExpression> target;
            if (!fieldName.empty()) {
                for (auto& m : instanceMembers) {
                    if (m && fieldMatches(m, fieldName)) { target = m; break; }
                }
                if (!target) {
                    std::string availableFields;
                    for (const auto& m : instanceMembers) {
                        if (m) availableFields += " - " + m->getName() + "\n";
                    }
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("'%s' has no field '%s'", objectType.c_str(), fieldName.c_str()),
                        "Available fields:\n" + availableFields,
                        getSpan()
                    );
                    return nullptr;
                }
            } else {
                if (positional < instanceMembers.size()) target = instanceMembers[positional];
                ++positional;
                if (!target) {
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("Too many initialisers for '%s' (it has %zu fields)",
                                              objectType.c_str(), instanceMembers.size()),
                        "Remove the extra values or add a constructor.",
                        getSpan()
                    );
                    return nullptr;
                }
            }

            extendContextOf(valueStmt);
            auto valueExpr = valueStmt ? valueStmt->express(scope) : nullptr;
            if (!valueExpr) {
                console.reportError(
                    Console::TYPE_ERROR,
                    Console::formatString("Invalid initialiser for '%s.%s'", objectType.c_str(),
                                          target->getName().c_str()),
                    "Check the expression on the right-hand side.",
                    getSpan()
                );
                return nullptr;
            }
            target->value = valueExpr;
        }
    }

    auto instance = std::make_shared<InstanceExpression>(
        objectType,
        actualInstanceName,  // Always has a name now
        instanceMembers
    );

    // Store in scope with the actual name
    scope->set(actualInstanceName, instance);
    
    instance->instanceType = scope->getType(objectType);
    instance->type = scope->getType(objectType);
    setType(instance->type);
    setRootType(type);
    scope->set(instanceName, instance);
    call->setSpan(this->getSpan());
    instance->setSpan(this->getSpan());
    
    // Check if constructor exists and we have arguments to pass to it (not for a field literal: see above)
    if (!literalInit && !scope->getOverloads(objectType + ".constructor").empty()) {
        DEBUG_LOG("Found constructor for '" + objectType + "', calling with provided arguments");
        
        std::vector<std::shared_ptr<Expression>> ctorExpressions;
        ctorExpressions.push_back(instance);
        
        // Create 'this' argument for constructor
        auto thisArg = std::make_shared<ReferenceTo>(actualInstanceName);
        thisArg->setSpan(this->getSpan());
        auto thisArgType = scope->getType(objectType);
        thisArg->setType(Type::createPointerType(thisArgType));
        thisArg->setRootType(thisArg->getType());
        
        // Create copy of constructor args and insert 'this' at the beginning
        std::vector<std::shared_ptr<Statement>> ctorArgs = constructorArgs;
        ctorArgs.insert(ctorArgs.begin(), thisArg);
        
        DEBUG_LOG("The 'this' arg is of instance '" + instanceName + "' and of type '" + thisArg->getType()->toString() + "'.");
        
        // Call constructor with the provided arguments
        auto ctorCall = std::make_shared<Call>(objectType + ".constructor", instanceName, ctorArgs)->express(scope);
        if (!ctorCall) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Verify constructor for '%s' accepts provided arguments\n"
                "2. Check argument types and count\n"
                "3. Add debug output for constructor arguments",
                objectType.c_str()
            );
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to call constructor for '%s'",
                                 objectType.c_str()),
                suggestion,
                getSpan()
            );
            return nullptr;
        }
        
        ctorExpressions.push_back(ctorCall);
        auto constructionBlock = std::make_shared<BlockExpression>(ctorExpressions);
        constructionBlock->setSpan(this->getSpan());
        return constructionBlock;
    }
    
    // No constructor: any arguments were applied to the fields above.
    return instance;
}

} // namespace Omniscript