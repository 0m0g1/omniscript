// MemberAccessStatement.cpp
#include <unordered_set>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>

#include <omniscript/Semantic/Genericinstantiator.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/FunctionExpression.h>
#include <omniscript/Expressions/FunctionInputExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/AccessExpressions.h>
#include <omniscript/Expressions/AggregateExpressions.h>
#include <omniscript/Expressions/AssignmentExpression.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Expressions/VariableAccessExpression.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Safety/NullCheckLint.h>
#include <omniscript/Expressions/EntityExpressions.h>
#include <omniscript/Expressions/NullableExpressions.h>   // NEW: NullableValueExpression, NullableValueOrExpression

namespace Omniscript {

namespace {
// `Stats?` has no members of its own: member lookups (fields and methods) go through the wrapped
// type, otherwise the base type name comes out as "<null>" and `r.report()` is looked up as
// "<null>.report".
std::shared_ptr<Type> unwrapNullableType(std::shared_ptr<Type> t) {
    while (auto nullable = std::dynamic_pointer_cast<NullableType>(t)) {
        if (!nullable->innerType) break;
        t = nullable->innerType;
    }
    return t;
}

// `Alias.NAME` where `Alias` is `module Alias = import ...;` and NAME is a module-level variable,
// constant or function-pointer variable. Module-level variables are stored in scope under their BARE
// name only (see CreateModule::reinterprateStatement), so the alias-qualified lookup used for
// functions never finds them, and the alias itself has no type ("<null>"). Returns the module if
// `alias` names one that declares `member`, else nullptr.
std::shared_ptr<ModuleExpression> findModuleWithMember(SymbolTableType scope, const std::string& alias,
                                                       const std::vector<std::string>& accessContext,
                                                       const std::string& member) {
    if (alias.empty()) return nullptr;
    std::vector<std::string> candidates{alias};
    std::string qualified;
    for (const auto& context : accessContext) {
        if (!qualified.empty()) qualified += ".";
        qualified += context;
        candidates.push_back(qualified + "." + alias);
    }
    for (const auto& name : candidates) {
        if (auto mod = std::dynamic_pointer_cast<ModuleExpression>(scope->get(name))) {
            if (mod->getMember(member)) return mod;
        }
    }
    return nullptr;
}

// The scope key for `alias.member`: the selected module's own unique name for it.
// Entries not in `globals` (externs) are still stored under their bare name.
std::string moduleVariableName(const std::shared_ptr<ModuleExpression>& module, const std::string& member) {
    auto it = module->globals.find(member);
    return it == module->globals.end() ? member : it->second;
}
} // namespace

bool isStaticClassMember(const std::string& className, const std::string& member);   // PrototypeStatements.cpp

// Nearest base class (not `className` itself) that declares the method `method`; empty when none does.
std::string findMethodOwnerInBases(SymbolTableType scope, const std::string& className, const std::string& method) {
    std::unordered_set<std::string> seen{ className };
    std::string current = className;
    while (true) {
        auto base = getBaseClassType(scope, current);
        if (!base || !seen.insert(base->name).second) return "";
        const std::string qualified = base->name + "." + method;
        if (scope->get(qualified) || !scope->getOverloads(qualified).empty()) return base->name;
        current = base->name;
    }
}

MemberAccess::MemberAccess(const std::string& obj, const std::string& member, std::shared_ptr<Statement> assignVal) {
    this->objectName = obj;
    this->memberName = member;
    this->name = obj;
    setAssignmentValueTo(assignVal);
}

MemberAccess::MemberAccess(std::shared_ptr<Statement> obj, const std::string& member, std::shared_ptr<Statement> assignVal) {
    this->expr = obj;
    this->object = obj;
    this->memberName = member;
    // The object may be any expression (`(a + b).x`, `f().x`, a chained operator rewrite like `("[" + a) + "]"`);
    // express() evaluates it through `object`. `name` is only a convenience for plain named objects, and the
    // constructor has no span yet, so it must not report an error here.
    if (auto named = std::dynamic_pointer_cast<NamedStatement>(obj)) {
        this->name = named->getName();
    }
    setAssignmentValueTo(assignVal);
}

// Public methods
const std::shared_ptr<Statement>& MemberAccess::getObject() const {
    return object;
}

std::shared_ptr<Statement> MemberAccess::clone() const {
    auto cloned = object
        ? std::make_shared<MemberAccess>(expr->clone(), memberName, assignmentValue ? assignmentValue->clone() : nullptr)
        : std::make_shared<MemberAccess>(objectName, memberName, assignmentValue ? assignmentValue->clone() : nullptr);

    cloned->arguments.reserve(arguments.size());
    for (const auto& arg : arguments) {
        cloned->arguments.push_back(arg->clone());
    }
    cloned->isCall = isCall;
    cloned->setSpan(getSpan());
    return cloned;
}

std::shared_ptr<Statement> MemberAccess::evaluate(SymbolTableType scope) {
    return nullptr; // Evaluation logic to be filled
}

std::shared_ptr<Expression> MemberAccess::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    
    // Validate access context chain
    validateAccessChain(scope);

    // Enum member: `Color.Green` is the enumerator's integer constant.
    {
        std::string enumBaseName;
        if (!object) {
            enumBaseName = objectName;
        } else if (auto getter = std::dynamic_pointer_cast<GetVariable>(object)) {
            enumBaseName = getter->getName();
        }
        if (!enumBaseName.empty() && !isMethodCall() && arguments.empty()) {
            if (auto enumExpr = std::dynamic_pointer_cast<EnumExpression>(scope->get(enumBaseName))) {
                if (!enumExpr->enumerators.count(memberName)) {
                    std::string available;
                    for (const auto& entry : enumExpr->enumerators) {
                        available += " - " + entry.first + "\n";
                    }
                    console.reportError(
                        Console::TYPE_ERROR,
                        "Enum '" + enumBaseName + "' has no member '" + memberName + "'",
                        "To fix this:\n1. Check spelling of '" + memberName + "'\n2. Available members:\n" + available,
                        getSpan()
                    );
                    return nullptr;
                }
                auto constant = enumExpr->getExpression(memberName);
                if (!constant) return nullptr;
                if (auto copy = constant->clone()) constant = copy;
                constant->setSpan(getSpan());
                return constant;
            }
        }
    }
    
    // Step 7: `Class.method(args)` on a class NAME calls a static method: no receiver, no `this`. An instance method
    // called this way is an error; anything that is not a member of the class falls through to the normal paths.
    {
        std::string clsName;
        if (!object) {
            clsName = objectName;
        } else if (auto getter = std::dynamic_pointer_cast<GetVariable>(object)) {
            clsName = getter->getName();
        }
        const bool isClassName = !clsName.empty() && std::dynamic_pointer_cast<ClassExpression>(scope->get(clsName));

        // Step 7b: `Class.field` / `Class.field = v` reads or writes the static field's hidden global "Owner.field"
        // (Owner = the class or the nearest base that declares it).
        if (isClassName && !isMethodCall() && arguments.empty()) {
            std::string fieldOwner;
            std::string cur = clsName;
            for (int depth = 0; depth < 64 && !cur.empty(); ++depth) {
                if (isStaticClassMember(cur, memberName) && scope->get(cur + "." + memberName)) { fieldOwner = cur; break; }
                auto b = getBaseClassType(scope, cur);
                cur = b ? b->name : std::string();
            }
            if (!fieldOwner.empty()) {
                const std::string full = fieldOwner + "." + memberName;
                if (!checkClassMemberAccess(scope, fieldOwner, memberName, getSpan())) return nullptr;
                if (assignmentValue) {
                    std::shared_ptr<Type> existingType;
                    if (auto existing = scope->get(full)) existingType = existing->getType();
                    auto assign = std::make_shared<AssignVariable>(full, existingType, assignmentValue, /*isReassign=*/true);
                    assign->setSpan(this->getSpan());
                    return assign->express(scope);
                }
                auto fieldGet = std::make_shared<GetVariable>(full);
                fieldGet->setSpan(this->getSpan());
                auto fieldResult = fieldGet->express(scope);
                if (fieldResult && fieldResult->getType()) this->type = fieldResult->getType();
                return fieldResult;
            }
        }

        if (isClassName && (isMethodCall() || !arguments.empty()) &&
            memberName != "constructor" && memberName != "destructor") {
            std::string owner = clsName;
            const std::string qualified = clsName + "." + memberName;
            bool found = scope->get(qualified) || !scope->getOverloads(qualified).empty();
            if (!found) {
                owner = findMethodOwnerInBases(scope, clsName, memberName);
                found = !owner.empty();
            }
            if (found) {
                if (!isStaticClassMember(owner, memberName)) {
                    console.reportError(
                        Console::SEMANTIC_ERROR,
                        "Method '" + owner + "." + memberName + "' is not static, so it cannot be called on the class name '" + clsName + "'",
                        "To resolve this:\n1. Call it on an instance: `obj." + memberName + "(...)`\n"
                        "2. Or declare it `static` in '" + owner + "'",
                        getSpan());
                    return nullptr;
                }
                if (!checkClassMemberAccess(scope, owner, memberName, getSpan())) return nullptr;
                auto staticCall = std::make_shared<Call>(owner + "." + memberName, arguments);
                staticCall->setSpan(this->getSpan());
                auto staticResult = staticCall->express(scope);
                if (staticResult && staticResult->getType()) this->type = staticResult->getType();
                return staticResult;
            }
        }
    }

    // Get base expression and type info using public methods
    std::shared_ptr<Expression> baseExpr;
    std::string baseTypeName;
    std::string resolvedObjectName;
    
    // Resolve base expression manually since resolveBaseExpression might be private
    DEBUG_LOG("The object is " + (object ? object->toString() : "null"));
    
    if (!object) {
        // Handle string-based object name
        auto expr = scope->get(objectName);
        if (!expr) {
            console.reportError(Console::SEMANTIC_ERROR, "Variable '" + objectName + "' not found in scope", getSpan());
            return nullptr;
        }
        baseExpr = std::make_shared<VariableAccessExpression>(scope->resolveName(objectName), expr->getType());
        baseTypeName = extractTypeName(unwrapNullableType(expr->getType()));
        resolvedObjectName = objectName;
    } else {
        // Handle expression-based object
        baseExpr = object->express(scope);
        if (!baseExpr) {
            console.reportError(Console::SEMANTIC_ERROR, "Failed to evaluate base expression for member access", getSpan());
            return nullptr;
        }
        baseTypeName = extractTypeName(unwrapNullableType(baseExpr->getType()));
        if (auto named = std::dynamic_pointer_cast<NamedStatement>(object)) {
            resolvedObjectName = named->getName();
        }
    }
    
    if (!baseExpr) {
        return nullptr;
    }

    // `obj.field` / `this.field` where `field` is a static field of obj's class (or of a base): the instance is only
    // a spelling of the class, so it reads or writes the same hidden global as `Class.field`.
    if (!isMethodCall() && arguments.empty() && !baseTypeName.empty() &&
        std::dynamic_pointer_cast<ClassExpression>(scope->get(baseTypeName))) {
        std::string fieldOwner;
        std::string cur = baseTypeName;
        for (int depth = 0; depth < 64 && !cur.empty(); ++depth) {
            if (isStaticClassMember(cur, memberName) && scope->get(cur + "." + memberName)) { fieldOwner = cur; break; }
            auto b = getBaseClassType(scope, cur);
            cur = b ? b->name : std::string();
        }
        if (!fieldOwner.empty()) {
            const std::string full = fieldOwner + "." + memberName;
            if (!checkClassMemberAccess(scope, fieldOwner, memberName, getSpan())) return nullptr;
            if (assignmentValue) {
                std::shared_ptr<Type> existingType;
                if (auto existing = scope->get(full)) existingType = existing->getType();
                auto assign = std::make_shared<AssignVariable>(full, existingType, assignmentValue, /*isReassign=*/true);
                assign->setSpan(this->getSpan());
                return assign->express(scope);
            }
            auto fieldGet = std::make_shared<GetVariable>(full);
            fieldGet->setSpan(this->getSpan());
            auto fieldResult = fieldGet->express(scope);
            if (fieldResult && fieldResult->getType()) this->type = fieldResult->getType();
            return fieldResult;
        }
    }

    // `T?` intrinsics: `.value` and `.valueOr(d)`. These must be handled before the struct-field and
    // method paths below, which unwrap to T and would look up "<null>.value" / "<null>.valueOr".
    if (auto nullable = std::dynamic_pointer_cast<NullableType>(baseExpr->getType())) {
        if (memberName == "value" && !isMethodCall() && arguments.empty() && !assignmentValue) {
            if (SafeRegions::linting(getSpan())) {
                const std::string name = NullCheckLint::uncheckedValue(getSpan().start.filePath, getSpan().start.line);
                if (!name.empty()) {
                    // Underline exactly `name.value`.
                    FileSpan at = getSpan();
                    std::ifstream source(at.start.filePath);
                    std::string line;
                    for (size_t n = 0; n < at.start.line && std::getline(source, line); ++n) {}
                    const size_t found = line.find(name + ".value");
                    if (found != std::string::npos) {
                        at.start.col = found + 1;
                        at.end.line = at.start.line;
                        at.end.col = found + name.size() + 2;   // where the last token, `value`, begins
                    }
                    console.reportSafety(SafeRegions::contains(getSpan()),
                        "'" + name + ".value' is used without a null check; it reads as 0 when empty",
                        "Check `" + name + " != null` first, or use `" + name + ".valueOr(...)`", at);
                }
            }
            auto valueExpr = std::make_shared<NullableValueExpression>(baseExpr, nullable->innerType);
            valueExpr->setSpan(getSpan());
            this->type = nullable->innerType;
            return valueExpr;
        }
        if (memberName == "valueOr" && arguments.size() == 1 && !assignmentValue) {
            auto fallback = arguments[0]->express(scope);
            if (!fallback) return nullptr;
            auto orExpr = std::make_shared<NullableValueOrExpression>(baseExpr, fallback, nullable->innerType);
            orExpr->setSpan(getSpan());
            this->type = nullable->innerType;
            return orExpr;
        }
    }
    
    DEBUG_LOG("Base type name: " + baseTypeName + " (from '" +
              (baseExpr->getType() ? baseExpr->getType()->toString() : std::string("<no type>")) + "')");

    if (isMethodCall() || !arguments.empty()) {
        DEBUG_LOG("[MemberAccess] Detected method call: " + baseTypeName + "." + memberName);
        
        // Look for method with mangled name: TypeName.methodName
        std::string methodName = baseTypeName + "." + memberName;
        auto method = scope->get(methodName);
        
        if (!method) {
            // Check for overloaded methods
            auto overloads = scope->getOverloads(methodName);
            if (!overloads.empty()) {
                DEBUG_LOG("[MemberAccess] Found overloaded methods for: " + methodName);
                method = overloads[0]; // Use first overload for now
            }
        }

        // Step 2: a method that is not declared on this class may be inherited. The nearest base that declares it
        // wins; `this` is the same address (the base is embedded at element 0), typed as the base pointer.
        std::string methodOwner = baseTypeName;
        if (!method) {
            const std::string owner = findMethodOwnerInBases(scope, baseTypeName, memberName);
            if (!owner.empty()) {
                const std::string inheritedName = owner + "." + memberName;
                auto inherited = scope->get(inheritedName);
                if (!inherited) {
                    auto inheritedOverloads = scope->getOverloads(inheritedName);
                    if (!inheritedOverloads.empty()) inherited = inheritedOverloads[0];
                }
                if (inherited) {
                    method = inherited;
                    methodName = inheritedName;
                    methodOwner = owner;
                }
            }
        }

        // Step 5: access check on the class that declares the method (module aliases are not registered: allowed).
        if (method && !checkClassMemberAccess(scope, methodOwner, memberName, getSpan())) {
            return nullptr;
        }

        // Module alias call, e.g. `CMath.fabs(x)` with `module CMath = import "...";`.
        // The alias is not a value, so it has no type to mangle the method name from
        // (that is where "<null>.fabs" came from) and there is no 'this' argument.
        // Only alias-qualified names are tried: falling back to the bare name could
        // resolve to a wrapper of the same name (Math.os abs -> abs) and recurse forever.
        std::string moduleCallName;
        if (!method) {
            std::string aliasName = resolvedObjectName.empty() ? objectName : resolvedObjectName;
            std::vector<std::string> candidates;
            if (!aliasName.empty()) {
                candidates.push_back(aliasName + "." + memberName);
                std::string qualifiedName;
                for (const auto& context : accessContext) {
                    if (!qualifiedName.empty()) qualifiedName += ".";
                    qualifiedName += context;
                    candidates.push_back(qualifiedName + "." + aliasName + "." + memberName);
                }
            }
            for (const auto& candidate : candidates) {
                DEBUG_LOG("[MemberAccess] Trying module-qualified name: " + candidate);
                auto found = scope->get(candidate);
                if (!found) {
                    auto moduleOverloads = scope->getOverloads(candidate);
                    if (!moduleOverloads.empty()) found = moduleOverloads[0];
                }
                if (found) {
                    method = found;
                    moduleCallName = candidate;
                    break;
                }
            }
        }

        // `OGL.glGenBuffers(1, &id)`: a call through a module-level function-pointer variable. It is stored
        // under its bare name, which is exactly how code inside the module calls it.
        if (!method) {
            std::string aliasName = resolvedObjectName.empty() ? objectName : resolvedObjectName;
            auto owner = findModuleWithMember(scope, aliasName, accessContext, memberName);
            const std::string variableName = owner ? moduleVariableName(owner, memberName) : std::string();
            if (owner && scope->get(variableName)) {
                auto variableCall = std::make_shared<Call>(variableName, arguments);
                variableCall->setSpan(this->getSpan());
                auto result = variableCall->express(scope);
                if (result && result->getType()) this->type = result->getType();
                return result;
            }
        }

        if (!method) {
            auto userType = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(baseTypeName));
            if (userType) {
                for (int i = 0; i < (int)userType->paramTypes.size(); ++i) {
                    if (userType->paramTypes[i]->getParameterName() != memberName) continue;

                    auto fieldType = userType->paramTypes[i];
                    std::shared_ptr<Type> fnType = fieldType;
                    if (fieldType->isPointer() && fieldType->getPointeeType() &&
                        fieldType->getPointeeType()->isFunction()) {
                        fnType = fieldType->getPointeeType();
                    }
                    if (!fnType || !fnType->isFunction()) continue;

                    // Express `this.<field>` as a MemberAccessExpression getter.
                    // A function-typed field is stored as a pointer (llvm::FunctionType is unsized), so the getter must
                    // load a pointer. Typing the access as the bare function type made codegen load a function type,
                    // which aborts the engine (exit 0x80000003). The call below still uses fnType for the signature.
                    std::shared_ptr<Type> loadType = fieldType;
                    if (fieldType->isFunction()) loadType = Type::createPointerType(fieldType);
                    auto fieldAccess = std::make_shared<MemberAccessExpression>(
                        baseExpr, baseTypeName, resolvedObjectName, memberName,
                        i, loadType, nullptr);
                    fieldAccess->type = loadType;
                    fieldAccess->setSpan(this->getSpan());

                    // Express each argument.
                    std::vector<std::shared_ptr<Expression>> argExprs;
                    argExprs.reserve(arguments.size());
                    for (auto& a : arguments) {
                        auto e = a->express(scope);
                        if (!e) return nullptr;
                        argExprs.push_back(e);
                    }

                    // Build the call-through-pointer CallExpression (Fix 4 ctor).
                    auto callExpr = std::make_shared<CallExpression>(
                        fieldAccess, argExprs,
                        std::dynamic_pointer_cast<FunctionType>(fnType));
                    callExpr->setSpan(this->getSpan());
                    return callExpr;
                }
            }
        }
        
        if (method) {
            DEBUG_LOG("[MemberAccess] Found method: " + methodName);

            if (!moduleCallName.empty()) {
                auto moduleCall = std::make_shared<Call>(moduleCallName, arguments);
                moduleCall->setSpan(this->getSpan());
                auto result = moduleCall->express(scope);
                if (result && result->getType()) {
                    this->type = result->getType();   // ← NEW
                }
                return result;
            }
            
            // Create the 'this' argument for the method call
            std::shared_ptr<Statement> thisArgument;
            
            if (object) {
                // For nested access like this.position.log(), use the object directly
                // Don't create a MemberAccess with the method name - methods aren't data members!
                thisArgument = object;
            } else {
                // Simple case: just use the object name
                auto getVar = std::make_shared<GetVariable>(objectName);
                getVar->setSpan(this->getSpan());
                thisArgument = getVar;
            }
            
            // Prefer the 'this' pointer type declared by the resolved method's own signature,
            // so the argument and parameter share the same type object (no fresh
            // createPointerType per evaluation).
            std::shared_ptr<Type> thisPtrType;
            if (auto funcExpr = std::dynamic_pointer_cast<FunctionExpression>(method)) {
                auto sigParams = funcExpr->getParameters();
                if (!sigParams.empty()) {
                    if (auto first = std::dynamic_pointer_cast<FunctionInputExpression>(sigParams[0])) {
                        auto sigType = first->getType();
                        if (sigType && sigType->isPointer() &&
                            (extractTypeName(sigType) == baseTypeName || extractTypeName(sigType) == methodOwner)) {
                            thisPtrType = sigType;
                        }
                    }
                }
            }

            std::shared_ptr<Statement> thisRef;
            auto baseType = unwrapNullableType(baseExpr->getType());
            if (baseType && baseType->isPointer()) {
                // The base is already a pointer (e.g. 'this' inside a method): pass it as-is
                // instead of taking the address of a pointer (which gave '* * T').
                thisRef = thisArgument;
            } else {
                auto ref = std::make_shared<ReferenceTo>(thisArgument);
                ref->setType(thisPtrType ? thisPtrType : Type::createPointerType(baseType));
                ref->setRootType(ref->getType());
                thisRef = ref;
            }
            // Without a span, downstream diagnostics print u64(-1):u64(-1)
            thisRef->setSpan(this->getSpan());
            
            // Insert the object reference as the first argument
            std::vector<std::shared_ptr<Statement>> methodArgs;
            methodArgs.push_back(thisRef);
            
            // Add the original arguments
            methodArgs.insert(methodArgs.end(), arguments.begin(), arguments.end());
            
            DEBUG_LOG("[MemberAccess] Creating method call with " + std::to_string(methodArgs.size()) + 
                    " arguments, first arg (this): " + thisRef->toString() + 
                    " of type: " + (thisPtrType ? thisPtrType->toString() : baseType->toString()));
            
            // Create a Call statement to handle the method call properly
            // IMPORTANT: Don't set access context on the method call to avoid contextual name building
            auto methodCall = std::make_shared<Call>(methodName, methodArgs);
            // methodCall->setAccessContext(accessContext); // Remove this line!
            methodCall->setSpan(this->getSpan());
            // `super.f()` (receiver `this.__base`) must not dispatch virtually, or it would reach the override again.
            if (auto recv = std::dynamic_pointer_cast<MemberAccess>(object)) {
                methodCall->staticDispatch = recv->memberName == "__base";
            }
            
            auto result = methodCall->express(scope);
            if (result && result->getType()) {
                this->type = result->getType();       // ← NEW
            }
            return result;
        } else {
            console.reportError(Console::SEMANTIC_ERROR, "Method '" + methodName + "' not found in scope", getSpan());
            return nullptr;
        }
    }

    // `Alias.NAME` on a module alias: read or reassign the module-level variable.
    {
        std::string aliasName = resolvedObjectName.empty() ? objectName : resolvedObjectName;
        auto owner = findModuleWithMember(scope, aliasName, accessContext, memberName);
        const std::string variableName = owner ? moduleVariableName(owner, memberName) : std::string();
        if (owner && scope->get(variableName)) {
            if (assignmentValue) {
                // A module's own code can assign to its own module-level variables.
                // `extendContextOf` rewrites a bare `rules = r` inside the module's
                // functions to `CSS.rules = r`, which lands here — that's intra-module
                // access, not "from outside". Detect it via the access context and
                // route to a normal reassignment of the bare variable (which is how
                // the module-level variable was actually registered, see
                // CreateModule::reinterprateStatement).
                bool insideModule = false;
                for (const auto& ctx : accessContext) {
                    if (ctx == aliasName) { insideModule = true; break; }
                }
                if (!insideModule) {
                    console.reportError(Console::SEMANTIC_ERROR,
                        "Assigning to module variable '" + aliasName + "." + memberName +
                        "' from outside the module is not supported.",
                        getSpan());
                    return nullptr;
                }

                // Use the type the module variable was registered with; the
                // constructor stores it via setType(), and AssignVariable::express
                // needs it to check compatibility with the RHS.
                std::shared_ptr<Type> existingType;
                if (auto existing = scope->get(variableName)) {
                    existingType = existing->getType();
                }

                // isReassign=true: this is an assignment to an existing variable,
                // not a fresh `let`/`const` declaration.
                auto assign = std::make_shared<AssignVariable>(
                    variableName, existingType, assignmentValue, /*isReassign=*/true);
                assign->setSpan(this->getSpan());
                return assign->express(scope);
            }

            auto variableGet = std::make_shared<GetVariable>(variableName);
            variableGet->setSpan(this->getSpan());
            auto result = variableGet->express(scope);
            if (result && result->getType()) this->type = result->getType();
            return result;
        }
    }

    // `Alias.fn` used as a value (`apply(M.fn)`, `let f = M.fn;`): a module function that is not called.
    // The alias has no type, so the data-member path below fails with "Type '<null>' is not a user-defined
    // type" (BUG-013). Resolve it the way the call path does (alias-qualified names) and express the
    // function name as a value.
    if (!assignmentValue && arguments.empty() && !isMethodCall() && baseExpr &&
        (!baseExpr->getType() || baseTypeName == "<null>")) {   // module alias type is Invalid, not null (BUG-013)
        std::string aliasName = resolvedObjectName.empty() ? objectName : resolvedObjectName;
        std::vector<std::string> candidates;
        if (!aliasName.empty()) {
            candidates.push_back(aliasName + "." + memberName);
            std::string qualifiedName;
            for (const auto& context : accessContext) {
                if (!qualifiedName.empty()) qualifiedName += ".";
                qualifiedName += context;
                candidates.push_back(qualifiedName + "." + aliasName + "." + memberName);
            }
        }
        for (const auto& candidate : candidates) {
            if (!scope->get(candidate) && scope->getOverloads(candidate).empty()) continue;
            auto fnValue = std::make_shared<GetVariable>(candidate);
            fnValue->setSpan(this->getSpan());
            auto result = fnValue->express(scope);
            if (result) {
                if (result->getType()) this->type = result->getType();
                return result;
            }
        }
    }

    // Original member access logic for data members
    // Get user-defined type
    auto userType = getUserDefinedType(scope, baseTypeName);
    if (!userType) {
        return nullptr;
    }
    
    // Find member and set type. A field that is not declared on this class may be inherited: walk the base chain
    // and reach it through the embedded base (`d.n` is `d.__base.n`, one hop per level), reusing the ordinary
    // nested-field codegen.
    auto probeField = [](const std::shared_ptr<UserDefinedType>& t, const std::string& field) -> int {
        for (int i = 0; i < (int)t->paramTypes.size(); ++i) {
            if (t->paramTypes[i] && t->paramTypes[i]->getParameterName() == field) return i;
        }
        return -1;
    };

    std::shared_ptr<Expression> accessBase = baseExpr;
    std::string accessBaseTypeName = baseTypeName;
    int memberIndex = probeField(userType, memberName);
    if (memberIndex >= 0) {
        setType(userType->paramTypes[memberIndex]);   // findMemberIndex did this for a direct member
    }
    if (memberIndex < 0) {
        std::shared_ptr<UserDefinedType> current = userType;
        for (int depth = 0; depth < 64; ++depth) {   // the bound only guards against a corrupt cyclic chain
            auto base = getBaseClassType(scope, current->name);
            if (!base) break;
            const int hopIndex = probeField(current, kClassBaseField);
            if (hopIndex < 0) break;
            auto hopType = current->paramTypes[hopIndex];
            auto hop = std::make_shared<MemberAccessExpression>(
                accessBase, accessBaseTypeName, resolvedObjectName, kClassBaseField,
                hopIndex, hopType, nullptr
            );
            hop->type = hopType;
            hop->setSpan(this->getSpan());
            accessBase = hop;
            accessBaseTypeName = base->name;
            current = base;
            const int found = probeField(current, memberName);
            if (found >= 0) {
                memberIndex = found;
                setType(current->paramTypes[found]);   // what findMemberIndex does for a direct member
                break;
            }
        }
    }
    // Step 5: the field was found (directly or through the base chain); accessBaseTypeName is the class that declares it.
    if (memberIndex >= 0 && !checkClassMemberAccess(scope, accessBaseTypeName, memberName, getSpan())) {
        return nullptr;
    }
    if (memberIndex < 0) {
        accessBase = baseExpr;                 // report against the type that was named, with its member list
        accessBaseTypeName = baseTypeName;
        memberIndex = findMemberIndex(userType);
    }
    if (memberIndex == -1) {
        return nullptr;
    }
    
    // Handle assignment if present
    auto assignmentExpr = processAssignment(scope);
    if (assignmentValue && !assignmentExpr) {
        return nullptr;
    }
    
    // Create final expression
    auto result = std::make_shared<MemberAccessExpression>(
        accessBase, accessBaseTypeName, resolvedObjectName, memberName, 
        memberIndex, type, assignmentExpr
    );
    result->type = type;
    result->setSpan(this->getSpan());
    return result;
}

std::string MemberAccess::toString() const {
    std::string base = object ? "ObjectMember(" + object->toString() + ")" : objectName;
    base += "." + memberName;

    if (isCall) {
        std::string argsStr = "(";
        for (size_t i = 0; i < arguments.size(); ++i) {
            argsStr += arguments[i] ? arguments[i]->toString() : "null";
            if (i + 1 < arguments.size()) argsStr += ", ";
        }
        argsStr += ")";
        return "Call: " + base + argsStr;
    } else if (isSetter()) {
        return "Set: " + base + " = " + (assignmentValue ? assignmentValue->toString() : "null");
    } else {
        return "Get: " + base;
    }
}

std::string MemberAccess::formatError(const std::string& msg) const {
    return "Error in '" + toString() + "'.\n" + msg;
}

// Private helper method implementations
void MemberAccess::validateAccessChain(SymbolTableType scope) {
    if (accessContext.empty()) return;
    
    std::string prefix = accessContext[0];
    for (size_t i = 0; i + 1 < accessContext.size(); ++i) {
        const std::string& baseName = accessContext[i];
        const std::string& memberName = accessContext[i + 1];

        // `this` is the implicit receiver of a method/constructor, not a member of the class: looking it up
        // in ClassExpression::members always failed ("Member 'this' not found in class 'C'") and the
        // compiler then crashed on the null result (BUG-015). Access to the class's own members is allowed.
        if (memberName == "this" || baseName == "this") continue;

        // A module alias (`module Console = import ...;`) used inside a class body is not a member of the class:
        // `Console.println(...)` in a method/destructor of `A` put "Console" after "A" in the access context and
        // validateAccessiblity then reported "Member 'Console' not found in class 'A'".
        if (std::dynamic_pointer_cast<ModuleExpression>(scope->get(memberName)) ||
            std::dynamic_pointer_cast<ModuleExpression>(scope->get(baseName + "." + memberName))) continue;

        DEBUG_LOG("Validating access for '" + memberName + "' in '" + baseName + "'.");
        validateAccessiblity(baseName, memberName, scope);
    }
}

std::tuple<std::shared_ptr<Expression>, std::string, std::string> 
MemberAccess::resolveBaseExpression(SymbolTableType scope) {
    DEBUG_LOG("The object is " + (object ? object->toString() : "null"));
    
    if (!object) {
        return resolveVariableBase(scope, objectName);
    }
    
    if (auto getter = std::dynamic_pointer_cast<GetVariable>(object)) {
        return resolveVariableBase(scope, getter->getName());
    }
    
    if (auto memberAcc = std::dynamic_pointer_cast<MemberAccess>(object)) {
        return resolveChainedAccess(scope, memberAcc);
    }
    
    // General expression case
    auto baseExpr = object->express(scope);
    if (!baseExpr) {
        console.reportError(Console::SEMANTIC_ERROR, "Failed to evaluate base expression for member access", getSpan());
        return {nullptr, "", ""};
    }
    
    auto baseTypeName = extractTypeName(baseExpr->getType());
    return {baseExpr, baseTypeName, ""};
}

std::tuple<std::shared_ptr<Expression>, std::string, std::string>
MemberAccess::resolveVariableBase(SymbolTableType scope, const std::string& varName) {
    auto [expr, resolvedName] = findVariableInScope(scope, varName);
    if (!expr) {
        console.reportError(Console::SEMANTIC_ERROR, "Variable '" + varName + "' not found in current or contextual scope", getSpan());
        return {nullptr, "", ""};
    }
    
    auto baseTypeName = extractTypeName(expr->getType());
    auto baseExpr = std::make_shared<VariableAccessExpression>(scope->resolveName(resolvedName), expr->getType());
    
    DEBUG_LOG("Resolved variable '" + varName + "' as type '" + baseTypeName + "'");
    return {baseExpr, baseTypeName, resolvedName};
}

std::tuple<std::shared_ptr<Expression>, std::string, std::string>
MemberAccess::resolveChainedAccess(SymbolTableType scope, std::shared_ptr<MemberAccess> memberAcc) {
    auto baseExpr = memberAcc->express(scope);
    if (!baseExpr) {
        console.reportError(Console::SEMANTIC_ERROR, "Failed to evaluate chained member access base expression", getSpan());
        return {nullptr, "", ""};
    }
    
    auto baseTypeName = extractTypeName(baseExpr->getType());
    auto resolvedName = memberAcc->getName();
    
    DEBUG_LOG("Chained access resolved to type '" + baseTypeName + "'");
    return {baseExpr, baseTypeName, resolvedName};
}

std::pair<std::shared_ptr<Expression>, std::string>
MemberAccess::findVariableInScope(SymbolTableType scope, const std::string& varName) {
    // Try direct lookup first
    if (auto expr = scope->get(varName)) {
        return {expr, varName};
    }
    
    // Try contextual lookups
    std::string qualifiedName;
    for (const auto& context : accessContext) {
        if (!qualifiedName.empty()) qualifiedName += ".";
        qualifiedName += context;
        
        std::string fullName = qualifiedName + "." + varName;
        if (auto expr = scope->get(fullName)) {
            DEBUG_LOG("[MemberAccess] Found contextual name: " + fullName);
            return {expr, fullName};
        }
    }
    
    return {nullptr, ""};
}

std::string MemberAccess::extractTypeName(std::shared_ptr<Type> type) {
    // `o: Buf&` names the same struct as its referent: look through references first.
    while (type && type->isReference()) type = type->getReferencedType();
    if (!type) return "<null>";

    auto pointee = type->getBasePointeeType();

    // NEW: on-demand instantiation. When the base expression's type is a
    // generic instance (Iter<i32>, MapIter<i64,f64>, ...) that no code path
    // has materialized yet, create it now. Otherwise getUserDefinedType
    // will fail to find "Iter_i32" in scope because it was never added.
    auto ensureIfGeneric = [](std::shared_ptr<Type> t) {
        if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(t)) {
            if (!udt->templateName.empty() && !udt->typeArgs.empty()
                && GenericInstantiator::hasTemplate(udt->templateName)) {
                GenericInstantiator::ensureInstance(udt);
            }
        }
    };

    if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(type)) {
        ensureIfGeneric(type);
        DEBUG_LOG("Direct type: " + udt->toString());
        return canonicalTypeName(udt->name);
    }

    if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(pointee)) {
        ensureIfGeneric(pointee);
        DEBUG_LOG("Pointee type: " + udt->toString());
        return canonicalTypeName(udt->name);
    }

    if (pointee) {
        DEBUG_LOG("Fallback pointee: " + pointee->kindName());
        return pointee->getName();
    }

    return "<null>";
}

std::shared_ptr<UserDefinedType> 
MemberAccess::getUserDefinedType(SymbolTableType scope, const std::string& typeName) {
    auto userType = std::dynamic_pointer_cast<UserDefinedType>(scope->getType(typeName));
    if (!userType) {
        if (auto type = scope->getType(typeName)) {
            DEBUG_LOG("Found type but not UDT: " + type->toString());
        } else {
            DEBUG_LOG("No type definition found for: " + typeName);
        }
        console.reportError(Console::TYPE_ERROR, "Type '" + typeName + "' is not a user-defined type.", getSpan());
    }
    return userType;
}

int MemberAccess::findMemberIndex(std::shared_ptr<UserDefinedType> userType) {
    for (int i = 0; i < userType->paramTypes.size(); ++i) {
        if (userType->paramTypes[i]->getParameterName() == memberName) {
            setType(userType->paramTypes[i]);
            return i;
        }
    }
    
    std::string available;
    for (size_t i = 0; i < userType->paramTypes.size(); ++i) {
        if (userType->paramTypes[i]->getParameterName() == kClassBaseField) continue;   // internal: the embedded base
        available += "[" + std::to_string(i) + "] '" +
                     userType->paramTypes[i]->getParameterName() + "' ";
    }
    console.reportError(Console::TYPE_ERROR, "Type '" + userType->name + "' has no member '" + memberName +
                  "'. Members: " + available, getSpan());
    return -1;
}

std::shared_ptr<Expression> 
MemberAccess::processAssignment(SymbolTableType scope) {
    if (!assignmentValue) {
        return nullptr;
    }
    
    extendContextOf(assignmentValue);
    
    if (auto constructor = std::dynamic_pointer_cast<ObjectConstructorStatement>(assignmentValue)) {
        constructor->setInstanceName(getName());
    }
    
    auto assignmentExpr = assignmentValue->express(scope);
    if (!assignmentExpr) {
        console.reportError(Console::SEMANTIC_ERROR, "Failed to evaluate assignment expression", getSpan());
    }
    
    return assignmentExpr;
}

} // namespace Omniscript