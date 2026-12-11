#include <map>
#include <unordered_map>
#include <unordered_set>
#include <algorithm>
#include <typeinfo>
#include <omniscript/Types/Types.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Statements/StructConstructorStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Frontend/Parser.h>   // interfaceRegistry(), typeInterfaces()
#include <omniscript/Semantic/GenericInstantiator.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/EntityExpressions.h>   // EnumExpression
#include <omniscript/Expressions/BlockExpression.h>
#include <omniscript/Expressions/AssignmentExpression.h>   // VariableAssignment (step 7b static fields)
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
    // `result` is only a null placeholder when the parameter has no default; overload resolution needs the truth.
    param->hasDefault = isValidDefaultValue;
    param->hasDefaultValue = isValidDefaultValue;
    param->isRequired = !isValidDefaultValue;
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

std::shared_ptr<UserDefinedType> getBaseClassType(SymbolTableType scope, const std::string& className) {
    if (!scope) return nullptr;
    auto cls = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(className));
    if (!cls || cls->baseTypes.empty() || !cls->baseTypes.front()) return nullptr;
    // Re-resolve by name: types are cloned around, the registered one carries the full parameter list.
    auto base = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(cls->baseTypes.front()->getName()));
    return base ? base : std::dynamic_pointer_cast<UserDefinedType>(cls->baseTypes.front());
}

namespace {
using AccessLevel = MemberModifiers::AccessModifier;
// class -> member -> access. Overloads share one entry holding the most permissive level (public > protected > private).
std::unordered_map<std::string, std::unordered_map<std::string, AccessLevel>>& classAccessTable() {
    static std::unordered_map<std::string, std::unordered_map<std::string, AccessLevel>> table;
    return table;
}
// Step 7: class -> names of its static members (methods; static fields are not implemented yet).
std::unordered_map<std::string, std::unordered_set<std::string>>& classStaticTable() {
    static std::unordered_map<std::string, std::unordered_set<std::string>> table;
    return table;
}
int accessRank(AccessLevel a) { return a == AccessLevel::Public ? 2 : (a == AccessLevel::Protected ? 1 : 0); }

// The class whose code is being compiled in `scope`: a method body runs in a scope named 'Class.method' (nested blocks,
// lambdas and field defaults sit below it or in a scope named 'Class'), so every dotted prefix and segment of every scope
// name up the chain is tried against the registered classes.
std::string enclosingClassName(SymbolTableType scope) {
    auto& table = classAccessTable();
    for (auto s = scope; s; s = s->getParent()) {
        const std::string n = s->getName();
        if (n.empty()) continue;
        if (table.count(n)) return n;
        size_t pos = 0;
        while ((pos = n.find('.', pos)) != std::string::npos) {
            const std::string prefix = n.substr(0, pos);
            if (table.count(prefix)) return prefix;
            ++pos;
        }
        pos = 0;
        while (pos <= n.size()) {
            size_t dot = n.find('.', pos);
            const std::string seg = n.substr(pos, dot == std::string::npos ? std::string::npos : dot - pos);
            if (table.count(seg)) return seg;
            if (dot == std::string::npos) break;
            pos = dot + 1;
        }
    }
    return "";
}
} // namespace

// Step 7b: class -> the hidden global declarations (VariableAssignment "Class.field") of its static fields.
// IRGeneratorCodegen.cpp emits them right after the class's struct.
std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>>& classStaticInits() {
    static std::unordered_map<std::string, std::vector<std::shared_ptr<Expression>>> m;
    return m;
}

bool isStaticClassMember(const std::string& className, const std::string& member) {
    auto& t = classStaticTable();
    auto it = t.find(className);
    return it != t.end() && it->second.count(member) > 0;
}

// A bare name used inside a class's own code (method bodies, field defaults) that is a static field of that class or
// of one of its bases: returns the declaring class (the field's global is "Owner.name"), or "" when it is not one.
std::string findStaticFieldOwner(SymbolTableType scope, const std::string& member) {
    std::string cur = enclosingClassName(scope);
    for (int depth = 0; depth < 64 && !cur.empty(); ++depth) {
        if (isStaticClassMember(cur, member) && scope->get(cur + "." + member)) return cur;
        auto b = getBaseClassType(scope, cur);
        cur = b ? b->name : std::string();
    }
    return "";
}

void registerClassMemberAccess(const std::string& className, const std::string& member, MemberModifiers::AccessModifier access) {
    auto& entry = classAccessTable()[className];
    auto it = entry.find(member);
    if (it == entry.end() || accessRank(access) > accessRank(it->second)) entry[member] = access;
}

bool checkClassMemberAccess(SymbolTableType scope, const std::string& ownerClass, const std::string& member, const FileSpan& span) {
    auto& table = classAccessTable();
    auto cls = table.find(ownerClass);
    if (cls == table.end()) return true;
    auto it = cls->second.find(member);
    if (it == cls->second.end() || it->second == AccessLevel::Public) return true;

    const std::string ctx = enclosingClassName(scope);
    if (ctx == ownerClass) return true;
    if (it->second == AccessLevel::Protected && !ctx.empty()) {
        std::unordered_set<std::string> seen{ ctx };
        std::string current = ctx;
        while (true) {
            auto base = getBaseClassType(scope, current);
            if (!base || !seen.insert(base->name).second) break;
            if (base->name == ownerClass) return true;
            current = base->name;
        }
    }

    const bool isPrivate = it->second == AccessLevel::Private;
    const std::string level = isPrivate ? "private" : "protected";
    const std::string what = member == "constructor" ? "The constructor" : "Member '" + member + "'";
    console.reportError(
        Console::SEMANTIC_ERROR,
        what + " is " + level + " in class '" + ownerClass + "'" +
            (ctx.empty() ? "" : " (accessed from class '" + ctx + "')"),
        std::string("To resolve this:\n") +
        "1. Declare it `public` in '" + ownerClass + "'\n" +
        (isPrivate ? "2. Or add an accessor method to '" + ownerClass + "' and use that\n"
                   : "2. Or access it only from '" + ownerClass + "' and the classes derived from it\n") +
        "Class members are private unless marked `public` or `protected`.",
        span
    );
    return false;
}

std::string findFieldOwnerInBases(SymbolTableType scope, const std::string& className, const std::string& field) {
    std::unordered_set<std::string> seen{ className };
    std::string current = className;
    while (true) {
        auto base = getBaseClassType(scope, current);
        if (!base || !seen.insert(base->name).second) return "";
        for (const auto& p : base->paramTypes) {
            if (p && p->getParameterName() == field) return base->name;
        }
        current = base->name;
    }
}


// Step 6c: vtable registries (defined in IRGeneratorObjects.cpp) and the hidden-field test.
std::unordered_map<std::string, std::vector<std::string>>& classVTableSlots();
std::unordered_map<std::string, std::vector<std::string>>& classVTableKeys();
std::unordered_map<std::string, std::vector<unsigned>>& classVptrPaths();
static bool isHiddenClassField(const std::string& n) { return n == kClassBaseField || n == kClassVptrField; }

// ---- Step 6b: virtual / override / final / abstract bookkeeping (semantic checks only, no code generation yet) ----
namespace {
struct VirtualMethodInfo {
    std::string name;
    size_t paramCount = 0;     // without the implicit `this`
    bool isVirtual = false;    // virtual, override or abstract (or overriding an inherited virtual): takes part in dispatch
    bool isFinal = false;
    bool isAbstract = false;   // pure virtual: no body
    bool isStatic = false;     // static method: never implements (overrides) an inherited abstract instance method
};
// class -> the methods that class declares itself (inherited ones are found by walking the base chain)
std::unordered_map<std::string, std::vector<VirtualMethodInfo>>& classMethodTable() {
    static std::unordered_map<std::string, std::vector<VirtualMethodInfo>> table;
    return table;
}
std::unordered_set<std::string>& abstractClassSet() {
    static std::unordered_set<std::string> set;
    return set;
}
size_t methodParamCountWithoutThis(const std::shared_ptr<FunctionDeclaration>& fn) {
    size_t n = fn->parameters.size();
    if (n > 0) {
        auto first = std::dynamic_pointer_cast<ParameterStatement>(fn->parameters.front());
        if (first && first->getName() == "this") --n;
    }
    return n;
}
// Nearest base (not `startClass` itself) that declares a method `method` taking `paramCount` parameters.
const VirtualMethodInfo* findBaseMethod(SymbolTableType scope, const std::string& startClass, const std::string& method,
                                        size_t paramCount, std::string& ownerOut) {
    std::unordered_set<std::string> seen{ startClass };
    std::string current = startClass;
    while (true) {
        auto base = getBaseClassType(scope, current);
        if (!base || !seen.insert(base->name).second) return nullptr;
        auto it = classMethodTable().find(base->name);
        if (it != classMethodTable().end()) {
            for (const auto& m : it->second) {
                if (m.name == method && m.paramCount == paramCount) { ownerOut = base->name; return &m; }
            }
        }
        current = base->name;
    }
}
} // namespace

bool isAbstractClass(const std::string& className) {
    return abstractClassSet().count(className) > 0;
}

// For a bare call `method(...)` written inside a class: the class it is written in when that class or one of its bases
// declares `method` ("" otherwise). `isStaticOut` tells whether the nearest declaration is static; for a static method
// the declaring class is returned instead.
std::string findImplicitMethodOwner(SymbolTableType scope, const std::string& method, bool& isStaticOut) {
    isStaticOut = false;
    const std::string enclosing = enclosingClassName(scope);
    std::unordered_set<std::string> seen;
    std::string current = enclosing;
    while (!current.empty() && seen.insert(current).second) {
        auto it = classMethodTable().find(current);
        if (it != classMethodTable().end()) {
            for (const auto& m : it->second) {
                if (m.name != method) continue;
                isStaticOut = m.isStatic;
                return m.isStatic ? current : enclosing;
            }
        }
        auto base = getBaseClassType(scope, current);
        current = base ? base->name : std::string();
    }
    return "";
}

bool checkClassInstantiable(const std::string& className, const FileSpan& span) {
    if (!isAbstractClass(className)) return true;
    console.reportError(
        Console::SEMANTIC_ERROR,
        "Cannot create an instance of abstract class '" + className + "'",
        "To resolve this:\n"
        "1. Create an instance of a class derived from '" + className + "' that implements its abstract methods\n"
        "2. Or remove `abstract` from '" + className + "' and give every method a body",
        span
    );
    return false;
}

// Step 6d: the vtable slot a call `recv.method(<paramCount args>)` dispatches through, or -1 for a direct call (method not
// virtual, `final`, or the class not polymorphic). Used by codegen, which only has the class names:
// the chain is walked through classBaseNames(). `final` / non-virtual methods and non-polymorphic classes give -1.
int virtualDispatchSlotByName(const std::string& className, const std::string& method, size_t paramCount) {
    std::unordered_map<std::string, std::string>& classBaseNames();
    auto kit = classVTableKeys().find(className);
    if (kit == classVTableKeys().end()) return -1;
    const std::string key = method + "/" + std::to_string(paramCount);
    int slot = -1;
    for (size_t i = 0; i < kit->second.size(); ++i) {
        if (kit->second[i] == key) { slot = static_cast<int>(i); break; }
    }
    if (slot < 0) return -1;
    std::unordered_set<std::string> seen;
    std::string current = className;
    while (!current.empty() && seen.insert(current).second) {
        auto it = classMethodTable().find(current);
        if (it != classMethodTable().end()) {
            for (const auto& m : it->second) {
                if (m.name == method && m.paramCount == paramCount) return (m.isFinal || !m.isVirtual) ? -1 : slot;
            }
        }
        auto bit = classBaseNames().find(current);
        current = bit != classBaseNames().end() ? bit->second : std::string();
    }
    return -1;
}

std::shared_ptr<Expression> ConstructClassPrototype::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG();
    DEBUG_LOG("[ConstructClassPrototype] Constructing a class '" + getName() + "'.");

    // Step 8: `class Box<T> {...}` is a template: remember the members and emit nothing. Concrete instances are built by
    // GenericInstantiator::ensureInstance when `Box<int>` is first used (it re-expresses a non-generic class).
    if (isGeneric()) {
        GenericInstantiator::registerClassTemplate(name, body, parentClasses, isAbstract(), getTypeParams(), scope);
        return std::make_shared<BlockExpression>(std::vector<std::shared_ptr<Expression>>{});
    }

    std::vector<std::shared_ptr<Expression>> fields;
    std::vector<std::shared_ptr<Expression>> fieldDefaultExprs;   // per field, null = no default

    std::vector<std::shared_ptr<FunctionExpression>> constructors;
    std::shared_ptr<FunctionExpression> destructor = nullptr;

    // Step 1.5: single inheritance (BUG-010). The base is resolved BEFORE this class is registered, so
    // `class A : A` and a base declared later are reported instead of being ignored. The base is embedded as the
    // first field (kClassBaseField): a Base* and a Derived* share one address, the destructor member walk destroys
    // the base subobject after the derived members, and inherited members are reached through `__base`.
    std::shared_ptr<UserDefinedType> baseClass;
    if (!parentClasses.empty()) {
        if (parentClasses.size() > 1) {
            console.reportError(
                Console::SEMANTIC_ERROR,
                Console::formatString("Class '%s' lists %zu base classes; only single inheritance is supported",
                                      name.c_str(), parentClasses.size()),
                "To resolve this:\n"
                "1. Keep one base class: `class " + name + " : " + parentClasses.front() + " { ... }`\n"
                "2. Move the other base's members into the base you keep",
                getSpan()
            );
            return nullptr;
        }
        std::string parentName = parentClasses.front();
        // `class E : Parent<int>`: the parser spells a generic base "Parent_int"; instantiate it on demand.
        if (!scope->getType(parentName)) {
            std::string baseInstance;
            if (GenericInstantiator::ensureClassInstanceByCallee(parentName, baseInstance)) parentName = baseInstance;
        }
        baseClass = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(parentName));
        if (!baseClass) {
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Base class '%s' of class '%s' was not found in scope '%s'",
                                      parentName.c_str(), name.c_str(), scope->getName().c_str()),
                "To resolve this:\n"
                "1. Declare '" + parentName + "' before '" + name + "'\n"
                "2. Check the spelling and the module imports",
                getSpan()
            );
            return nullptr;
        }
        if (baseClass->kind != Kind::Class) {
            console.reportError(
                Console::TYPE_ERROR,
                Console::formatString("Class '%s' cannot inherit from '%s': it is not a class",
                                      name.c_str(), parentName.c_str()),
                "Only a `class` can be a base class; a `struct` has no inheritance.",
                getSpan()
            );
            return nullptr;
        }
    }

    // Step 2: Create class type
    std::vector<std::shared_ptr<Type>> baseTypes;
    if (baseClass) baseTypes.push_back(baseClass);
    auto classType = std::dynamic_pointer_cast<UserDefinedType>(
        Type::createUserDefinedType(name, Kind::Class, {}, {}, baseTypes));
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

    // Step 5: register the access level of every member BEFORE any body is compiled (a method body is checked against
    // it). A class member is private unless marked; constructors and destructors without a keyword stay public.
    classAccessTable().erase(name);
    classStaticTable().erase(name);
    classStaticInits().erase(name);
    {
        classAccessTable()[name];   // an empty entry still marks the class, so scope names resolve to it
        for (const auto& member : body) {
            const auto& mods = member->getModifiers();
            std::string mname = member->getName();
            if (mname.rfind(name + ".", 0) == 0) mname = mname.substr(name.size() + 1);   // methods may be named 'Class.method'
            const bool special = mname == "constructor" || mname == "destructor" || mname == name;
            AccessLevel level = mods.accessExplicit ? mods.access : (special ? AccessLevel::Public : AccessLevel::Private);
            registerClassMemberAccess(name, mname == name ? std::string("constructor") : mname, level);
            if (mods.isStatic && !special) classStaticTable()[name].insert(mname);
        }
    }


    // Step 6b: override / final / abstract rules. Everything is checked BEFORE any body is compiled, and every problem is
    // reported (not just the first). A class that breaks a rule is not built.
    classMethodTable().erase(name);
    abstractClassSet().erase(name);
    classVTableSlots().erase(name);
    classVTableKeys().erase(name);
    classVptrPaths().erase(name);
    bool introducesVptr = false;   // step 6c: this class adds the hidden __vptr field
    if (isAbstract()) abstractClassSet().insert(name);
    {
        bool rulesOk = true;
        auto report = [&](const std::string& msg, const std::string& hint, const FileSpan& at) {
            console.reportError(Console::SEMANTIC_ERROR, msg, hint, at);
            rulesOk = false;
        };

        std::vector<VirtualMethodInfo> own;
        for (const auto& member : body) {
            const auto& mods = member->getModifiers();
            auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue());
            std::string mname = member->getName();
            if (mname.rfind(name + ".", 0) == 0) mname = mname.substr(name.size() + 1);
            const bool isCtor = mname == "constructor" || mname == name;
            const bool isDtor = mname == "destructor" || mname == "~" + name;
            const FileSpan at = (func && func->getSpan().start.line > 0) ? func->getSpan() : getSpan();

            if (!func) {
                if (mods.isAbstract) {
                    report("'abstract' applies to methods only; '" + mname + "' in class '" + name + "' is a field",
                           "Remove `abstract`, or declare a method: `abstract " + mname + "() => int;`", at);
                }
                continue;
            }
            if (isCtor) {
                if (mods.isVirtual || mods.isOverride || mods.isAbstract || mods.isFinal || mods.isStatic) {
                    report("The constructor of class '" + name + "' cannot be virtual, override, abstract, final or static",
                           "Remove the modifier from the constructor.", at);
                }
                continue;
            }
            if (isDtor) {
                if (mods.isOverride || mods.isAbstract || mods.isStatic) {
                    report("The destructor of class '" + name + "' cannot be override, abstract or static",
                           "Use `virtual ~destructor()` in the base class; the derived destructor needs no modifier.", at);
                }
                {
                    // Step 6e: a virtual destructor takes a vtable slot (key "~destructor/0"); a destructor of a derived
                    // class is virtual when the nearest base destructor is.
                    std::string dtorOwner;
                    const VirtualMethodInfo* baseDtor = findBaseMethod(scope, name, "~destructor", 0, dtorOwner);
                    VirtualMethodInfo dinfo;
                    dinfo.name = "~destructor";
                    dinfo.paramCount = 0;
                    dinfo.isVirtual = mods.isVirtual || (baseDtor && baseDtor->isVirtual);
                    if (dinfo.isVirtual) own.push_back(dinfo);
                }
                continue;
            }

            if (mods.isStatic) {
                // Step 7: a static method has no receiver, so it never takes part in dispatch. It is recorded as a
                // non-virtual method: virtualDispatchSlotByName then stops here instead of reaching a base virtual.
                if (mods.isVirtual || mods.isOverride || mods.isAbstract) {
                    report("Static method '" + mname + "' in class '" + name + "' cannot be virtual, override or abstract",
                           "A static method belongs to the class, not to an instance: remove the modifier or remove `static`.", at);
                }
                VirtualMethodInfo sinfo;
                sinfo.name = mname;
                sinfo.paramCount = func->parameters.size();
                sinfo.isFinal = mods.isFinal;
                sinfo.isStatic = true;
                own.push_back(sinfo);
                continue;
            }
            const size_t pc = methodParamCountWithoutThis(func);
            std::string baseOwner;
            const VirtualMethodInfo* baseMethod = findBaseMethod(scope, name, mname, pc, baseOwner);

            if (baseMethod && baseMethod->isFinal) {
                report("Cannot override final method '" + mname + "' of class '" + baseOwner + "' in class '" + name + "'",
                       "To resolve this:\n1. Remove '" + mname + "' from '" + name + "'\n"
                       "2. Or remove `final` from '" + baseOwner + "." + mname + "'", at);
            } else if (mods.isOverride && (!baseMethod || !baseMethod->isVirtual)) {
                std::string why = "no base class of '" + name + "' declares a virtual method '" + mname + "' taking " +
                                  std::to_string(pc) + " parameter(s)";
                if (baseMethod) why = "'" + baseOwner + "." + mname + "' is not virtual";
                report("Method '" + mname + "' in class '" + name + "' is marked override, but " + why,
                       "To resolve this:\n1. Mark the base method `virtual` (or `abstract`)\n"
                       "2. Or remove `override`, or fix the name and the parameter count", at);
            }
            if (mods.isAbstract && mods.isFinal) {
                report("Method '" + mname + "' in class '" + name + "' cannot be both abstract and final",
                       "An abstract method has no body and must be overridden; remove one of the two modifiers.", at);
            }
            if (mods.isAbstract && !isAbstract()) {
                report("Class '" + name + "' declares abstract method '" + mname + "' but is not abstract",
                       "Declare the class `abstract class " + name + " { ... }`.", at);
            }

            VirtualMethodInfo info;
            info.name = mname;
            info.paramCount = pc;
            info.isVirtual = mods.isVirtual || mods.isOverride || mods.isAbstract || (baseMethod && baseMethod->isVirtual);
            info.isFinal = mods.isFinal;
            info.isAbstract = mods.isAbstract;
            own.push_back(info);
        }
        classMethodTable()[name] = own;

        // A class that is not abstract must implement every abstract method it inherits.
        if (!isAbstract()) {
            std::vector<std::string> chain;
            {
                std::unordered_set<std::string> seen;
                std::string current = name;
                while (!current.empty() && seen.insert(current).second) {
                    chain.push_back(current);
                    auto base = getBaseClassType(scope, current);
                    current = base ? base->name : "";
                }
                std::reverse(chain.begin(), chain.end());   // root first
            }
            std::map<std::string, std::pair<std::string, std::string>> pending;   // "name/paramCount" -> {owner, name}
            for (const auto& cls : chain) {
                auto it = classMethodTable().find(cls);
                if (it == classMethodTable().end()) continue;
                for (const auto& m : it->second) {
                    const std::string key = m.name + "/" + std::to_string(m.paramCount);
                    if (m.isAbstract) pending[key] = { cls, m.name };
                    else if (!m.isStatic) pending.erase(key);   // a static method does not implement an instance method
                }
            }
            for (const auto& entry : pending) {
                report("Class '" + name + "' does not implement abstract method '" + entry.second.second + "' declared in '" + entry.second.first + "'",
                       "To resolve this:\n1. Add `override " + entry.second.second + "(...) => ... { }` to '" + name + "'\n"
                       "2. Or declare '" + name + "' abstract", getSpan());
            }
        }

        if (!rulesOk) return nullptr;

        // Step 6c: vtable layout = the base's slots (same order), an override reuses its slot, a new virtual appends.
        {
            std::vector<std::string> slots, keys;
            std::vector<unsigned> path;
            bool basePolymorphic = false;
            if (baseClass) {
                auto kit = classVTableKeys().find(baseClass->name);
                auto sit = classVTableSlots().find(baseClass->name);
                auto pit = classVptrPaths().find(baseClass->name);
                if (kit != classVTableKeys().end() && sit != classVTableSlots().end() && pit != classVptrPaths().end()
                    && !kit->second.empty()) {
                    basePolymorphic = true;
                    keys = kit->second;
                    slots = sit->second;
                    path.push_back(0);   // through __base
                    path.insert(path.end(), pit->second.begin(), pit->second.end());
                }
            }
            bool ownVirtual = false;
            for (const auto& m : own) {
                if (!m.isVirtual) continue;
                ownVirtual = true;
                const std::string key = m.name + "/" + std::to_string(m.paramCount);
                const std::string impl = m.isAbstract ? std::string()
                                       : (m.name == "~destructor" ? name + ".destructor" : name + "." + m.name);
                size_t idx = keys.size();
                for (size_t i = 0; i < keys.size(); ++i) if (keys[i] == key) { idx = i; break; }
                if (idx == keys.size()) { keys.push_back(key); slots.push_back(impl); }
                else slots[idx] = impl;
            }
            if (basePolymorphic || ownVirtual) {
                if (!basePolymorphic) {
                    introducesVptr = true;
                    path = { baseClass ? 1u : 0u };   // right after __base (or element 0)
                }
                classVTableSlots()[name] = slots;
                classVTableKeys()[name] = keys;
                classVptrPaths()[name] = path;
            }
        }
    }

    // Step 1: Process parameters (fields). The embedded base, when there is one, is field 0.
    std::vector<std::shared_ptr<ClassMember>> fieldMembers;
    if (baseClass) {
        MemberModifiers baseModifiers;
        baseModifiers.access = MemberModifiers::AccessModifier::Private;
        // A clone: the loop below stamps the field name on the type object, which must not be the shared base type.
        fieldMembers.push_back(std::make_shared<ClassMember>(
            kClassBaseField, baseClass->clone(), nullptr, baseModifiers));
    }
    if (introducesVptr) {
        // Step 6c: hidden vtable pointer. A plain pointer field with no default: the constructors store the vtable.
        MemberModifiers vptrModifiers;
        vptrModifiers.access = MemberModifiers::AccessModifier::Private;
        fieldMembers.push_back(std::make_shared<ClassMember>(
            kClassVptrField, Type::createPointerType(resolveType({"int8"})), nullptr, vptrModifiers));
    }
    fieldMembers.insert(fieldMembers.end(), body.begin(), body.end());

    for (const auto& member : fieldMembers) {
        if (auto method = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            continue;
        }
        if (member->getModifiers().isStatic) {
            // Step 7b: a static field is NOT part of the instance layout. It is a module-level global named
            // "Class.field", declared here (before any method body is compiled) and emitted by codegen after the struct.
            const std::string fieldName = member->getName();
            const std::string fullName = name + "." + fieldName;
            const FileSpan at = member->getSpan().start.line > 0 ? member->getSpan() : getSpan();
            std::shared_ptr<Type> declared = member->getType();
            std::shared_ptr<Expression> init;
            if (member->getDefaultValue()) {
                init = member->getDefaultValue()->express(localScope);
                if (!init) {
                    console.reportError(Console::RUNTIME_ERROR,
                        "Failed to evaluate the initial value of static field '" + fieldName + "' in class '" + name + "'",
                        "To resolve this:\n1. Check the initializer expression\n2. A static initializer must not use `this`", at);
                    return nullptr;
                }
            }
            if (!declared && init) declared = init->getType();
            if (!declared) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Static field '" + fieldName + "' in class '" + name + "' needs a type (': Type') or an initial value.", "", at);
                return nullptr;
            }
            if (!init) init = std::make_shared<NullExpression>(declared);
            auto decl = std::make_shared<VariableAssignment>(fullName, init, true, false);
            decl->type = declared;
            decl->isGlobal = true;
            decl->isConstant = member->getModifiers().isConst;
            decl->setSpan(at);
            scope->setVariable(fullName, decl);
            classStaticInits()[name].push_back(decl);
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
        std::unordered_map<std::string, std::string>& classBaseNames();
        if (baseClass) classBaseNames()[name] = baseClass->name;
    }

    // Step 3: Process methods (functions, constructor, destructor)
    // Step 3.1: Register all methods (including constructor and destructor) in the current scope
    for (const auto& member : body) {
        if (auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            // Add implicit 'this' parameter before registration
            if (!member->getModifiers().isStatic) {   // step 7: a static method has no `this`
                auto thisParam = std::make_shared<ParameterStatement>("this");
                thisParam->setType(Type::createPointerType(classType));
                func->parameters.insert(func->parameters.begin(), std::dynamic_pointer_cast<Statement>(thisParam));
            }

            func->registerInScope(scope); // Register prototype in the current scope
        }
    }

    // Step 3.2: Compile method bodies and build expressions
    for (const auto& member : body) {
        if (auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getDefaultValue())) {
            auto funcName = func->getName();

            // Step 6c: an abstract method has no body and gets no emitted function (no missing-return warning).
            // Its prototype stays registered above; its vtable slot is null.
            if (member->getModifiers().isAbstract) continue;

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

    // Step 8: `new Box<int>(3)` arrives as type "Box_int" (the parser's generic spelling). If that names an instance of
    // a generic struct/class template, instantiate it and continue under the instance name.
    if (!scope->getType(objectType)) {
        std::string genericInstance;
        if (GenericInstantiator::ensureClassInstanceByCallee(objectType, genericInstance)) objectType = genericInstance;
    }
    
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
    
    if (!checkClassInstantiable(objectType, getSpan())) return nullptr;   // step 6b: abstract class

    type = scope->getType(objectType);
    
    // Always create instance with default values first (empty args)
    std::vector<std::shared_ptr<Statement>> emptyArgs = {};
    auto constructorCall = std::make_shared<Call>(objectType, emptyArgs);
    constructorCall->setSpan(getSpan());   // errors from the inner call (e.g. a private constructor) carry this location
    const int errorsBeforeCtorCall = console.getErrorCount();
    auto call = std::dynamic_pointer_cast<CallExpression>(constructorCall->express(scope));
    
    if (!call && console.getErrorCount() > errorsBeforeCtorCall) return nullptr;   // the inner call already said why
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
                    const std::string owner = findFieldOwnerInBases(scope, objectType, fieldName);
                    if (!owner.empty()) {
                        console.reportError(
                            Console::TYPE_ERROR,
                            Console::formatString("Field '%s' of '%s' is inherited from '%s' and cannot be set in a literal yet",
                                                  fieldName.c_str(), objectType.c_str(), owner.c_str()),
                            "Set it in a constructor of '" + objectType + "': `this." + fieldName + " = ...;`",
                            getSpan()
                        );
                        return nullptr;
                    }
                    std::string availableFields;
                    for (const auto& m : instanceMembers) {
                        if (m && !isHiddenClassField(m->getName())) availableFields += " - " + m->getName() + "\n";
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
                // The embedded base (field 0 of a derived class) is not initialised positionally.
                while (positional < instanceMembers.size() && instanceMembers[positional] &&
                       isHiddenClassField(instanceMembers[positional]->getName())) ++positional;
                if (positional < instanceMembers.size()) target = instanceMembers[positional];
                ++positional;
                if (!target) {
                    console.reportError(
                        Console::TYPE_ERROR,
                        Console::formatString("Too many initialisers for '%s' (it has %zu fields)",
                                              objectType.c_str(),
                                              static_cast<size_t>(std::count_if(instanceMembers.begin(), instanceMembers.end(),
                                                  [](const std::shared_ptr<MemberExpression>& m) { return m && !isHiddenClassField(m->getName()); }))),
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

// ---- Stage C1b: interface conformance (deferred pass; called by the backends after every top-level statement
// has been expressed, so free-form `T can I;` and free-form methods that come after the type are already known).
std::map<std::string, std::string>& interfaceSlotImpl();   // ParseObjects.cpp (C2a: slot -> implementation)

namespace {
std::string interfaceSigTypeText(SymbolTableType scope, const std::shared_ptr<Type>& t) {
    if (!t) return "void";
    std::shared_ptr<Type> r = t;
    if (r->isUnresolved()) {
        if (auto u = std::dynamic_pointer_cast<UnresolvedType>(r)) {
            auto found = scope->getType(u->joinedTypeString);
            if (found) r = found;
            else return u->joinedTypeString;
        }
    }
    if (auto p = std::dynamic_pointer_cast<PrimitiveType>(r)) {
        if (p->getKind() == Kind::Void) return "void";
    }
    return r->toString();
}
std::string interfaceSigText(SymbolTableType scope, const InterfaceMethodSig& sig) {
    std::string s = sig.name + "(";
    for (size_t i = 0; i < sig.paramTypes.size(); ++i) {
        if (i) s += ", ";
        s += interfaceSigTypeText(scope, sig.paramTypes[i]);
    }
    return s + ") => " + interfaceSigTypeText(scope, sig.returnType);
}
} // namespace

void checkInterfaceConformance(SymbolTableType scope) {
    if (!scope || typeInterfaces().empty()) return;

    for (const auto& entry : typeInterfaces()) {
        const std::string& typeName = entry.first;
        const bool typeKnown = static_cast<bool>(scope->getType(typeName));   // unknown: generic / qualified spelling, not checked yet
        std::unordered_set<std::string> promisedOnce;

        for (const auto& interfaceName : entry.second) {
            if (!promisedOnce.insert(interfaceName).second) {
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    "Type '" + typeName + "' promises interface '" + interfaceName + "' more than once",
                    "To resolve this:\n1. Keep a single `can " + interfaceName + "` for '" + typeName + "'",
                    FileSpan{});
                continue;
            }
            auto ifaceIt = interfaceRegistry().find(interfaceName);
            if (ifaceIt == interfaceRegistry().end()) {
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    "Type '" + typeName + "' promises interface '" + interfaceName + "', which is not declared",
                    "To resolve this:\n1. Declare `interface " + interfaceName + " { ... }`\n2. Or fix the interface name after `can`",
                    FileSpan{});
                continue;
            }
            if (!typeKnown) continue;

            std::string problems;
            for (const auto& sig : ifaceIt->second.methods) {
                const size_t sigIdx = static_cast<size_t>(&sig - ifaceIt->second.methods.data());
                const std::string want = interfaceSigText(scope, sig);
                const std::string wantRet = interfaceSigTypeText(scope, sig.returnType);

                // The type's own methods, then those of its base classes (an inherited method counts).
                std::vector<std::shared_ptr<FunctionExpression>> candidates;
                {
                    std::unordered_set<std::string> seen{ typeName };
                    std::string current = typeName;
                    while (!current.empty()) {
                        for (const auto& o : scope->getOverloads(current + "." + sig.name)) {
                            if (auto fe = std::dynamic_pointer_cast<FunctionExpression>(o)) candidates.push_back(fe);
                        }
                        auto base = getBaseClassType(scope, current);
                        if (!base || !seen.insert(base->name).second) break;
                        current = base->name;
                    }
                }

                bool satisfied = false;
                bool paramsMatched = false;
                std::string wrongReturn;
                for (const auto& fe : candidates) {
                    const size_t skip = (!fe->parameters.empty() && fe->parameters.front() &&
                                         fe->parameters.front()->name == "this") ? 1 : 0;
                    if (fe->paramTypes.size() < skip || fe->paramTypes.size() - skip != sig.paramTypes.size()) continue;
                    bool same = true;
                    for (size_t i = 0; i < sig.paramTypes.size() && same; ++i) {
                        same = interfaceSigTypeText(scope, fe->paramTypes[skip + i]) ==
                               interfaceSigTypeText(scope, sig.paramTypes[i]);
                    }
                    if (!same) continue;
                    paramsMatched = true;
                    const std::string have = interfaceSigTypeText(scope, fe->getReturnType());
                    if (have == wantRet) {
                        satisfied = true;
                        interfaceSlotImpl()[typeName + "|" + interfaceName + "|" + std::to_string(sigIdx)] = fe->mangledName;   // C2a: itable slot
                        break;
                    }
                    wrongReturn = have;
                }
                if (satisfied) continue;

                if (candidates.empty()) {
                    problems += "\n  - missing method `" + want + "`";
                } else if (!paramsMatched) {
                    problems += "\n  - `" + sig.name + "` exists but its parameters differ; the interface requires `" + want + "`";
                } else {
                    problems += "\n  - `" + sig.name + "` returns '" + wrongReturn + "' but the interface requires '" + wantRet + "'";
                }
            }

            if (!problems.empty()) {
                console.reportError(
                    Console::SEMANTIC_ERROR,
                    "Type '" + typeName + "' does not implement interface '" + interfaceName + "':" + problems,
                    "To resolve this:\n1. Add or fix the listed method(s) in '" + typeName + "'\n"
                    "2. Or remove `can " + interfaceName + "` from '" + typeName + "'",
                    FileSpan{});
            }
        }
    }
}


} // namespace Omniscript