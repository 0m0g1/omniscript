// src/Statements/ModuleAndImportStatements.cpp
// ModuleAndImportStatements.cpp
// src/Statements/ModuleAndImportStatements.cpp
#include <algorithm>
#include <filesystem>
#include <functional>
#include <unordered_map>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/ExpressionStatements.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Statements/StructConstructorStatement.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Semantic/Symboltable.h>

#include <omniscript/Expressions/AggregateExpressions.h>
#include <omniscript/Expressions/BlockExpression.h>
#include <omniscript/Expressions/ClassExpression.h>
#include <omniscript/Expressions/StructExpression.h>
#include <omniscript/Expressions/FunctionInputExpression.h>
#include <omniscript/extern/ExternResolver.h>
#include <omniscript/Statements/ExternHeaderBlock.h>
#include <omniscript/Modules/ModuleResolver.h>
#include <omniscript/Driver/BuildCache.h>

namespace Omniscript {

namespace {
std::string resolveSourcePath(const std::string& path, const std::string& importerFile) {
    namespace fs = std::filesystem;
    std::error_code ec;
    std::vector<fs::path> candidates;
    candidates.emplace_back(path);
    fs::path importerDir = importerFile.empty() ? fs::path() : fs::path(importerFile).parent_path();
    if (!importerDir.empty()) candidates.emplace_back(importerDir / path);
    const fs::path tcRoot = toolchainRoot().empty()
    ? fs::current_path()
    : toolchainRoot();

    std::string edition = Omniscript::latestEdition(tcRoot);
    if (edition.empty()) edition = "1";   // same fallback StdSource uses

    if (path.rfind("std/", 0) == 0 || path.rfind("std\\", 0) == 0) {
        fs::path rest = path.substr(4);
        for (const auto& dir : stdSearchDirs(tcRoot, edition))   // platform overlay first, same as `import std.x`
            candidates.emplace_back(dir / rest);
    } else if (path.rfind("standard/", 0) == 0 || path.rfind("standard\\", 0) == 0) {
        fs::path rest = path.substr(9);
        // Platform overlay: "standard/1/c/x.os" is looked up in standard/1/platform/<folder>/c/x.os first
        // (ahead of the cwd- and importer-relative candidates), the same overlay `import` uses.
        const std::string ed = rest.begin()->string();
        if (!ed.empty() && std::all_of(ed.begin(), ed.end(), [](char c) { return c >= '0' && c <= '9'; })) {
            const fs::path inEdition = rest.lexically_relative(ed);
            std::vector<fs::path> overlays;
            for (const auto& dir : stdSearchDirs(tcRoot, ed))
                if (dir != tcRoot / "standard" / ed) overlays.emplace_back(dir / inEdition);
            candidates.insert(candidates.begin(), overlays.begin(), overlays.end());
        }
        // "standard/1/c/x.os" already names its edition: resolve it as-is under the root.
        candidates.emplace_back(tcRoot / "standard" / rest);
        // "standard/c/x.os" is shorthand for the latest edition.
        for (const auto& dir : stdSearchDirs(tcRoot, edition))
            candidates.emplace_back(dir / rest);
    }
    for (const auto& c : candidates) {
        if (fs::is_regular_file(c, ec)) return c.string();
        BuildCache::global().recordMissing(c.string());
    }
    return path;
}

bool tryReadSource(const std::string& path, std::string& out) {
    try {
        out = readFile(path);
        BuildCache::global().record(path);
        return true;
    } catch (const std::exception&) {
        out.clear();
        return false;
    }
}
} // namespace

// ============================================================================
// renameTypeInPlace: recursively renames a UserDefinedType inside a compound
// type (pointer, reference, nullable). Mutates in place via the shared_ptr.
// Used by reinterprateStatement to rewrite struct method signature types
// (e.g. `out: Buffer*` -> `out: Mem.Buffer*`) so cross-references keep
// resolving after the struct itself is renamed.
// ============================================================================
std::string mangleTypeArgs(const std::vector<std::shared_ptr<Type>>& args);   // Genericinstantiator.cpp

namespace {
void renameTypeInPlace(std::shared_ptr<Type> type, const std::string& oldName, const std::string& newName,
                       const std::vector<std::string>& skip = {}) {
    if (!type) return;

    if (auto udt = std::dynamic_pointer_cast<UserDefinedType>(type)) {
        // Generic type parameters (T, U...) are placeholders resolved at instantiation,
        // never module members.
        // Generic arguments (`List<XmlNode*>`) can reference module types too.
        // The instance name is "<template>_<mangled args>"; keep it in step with renamed args,
        // because the instantiator derives the instance it creates from the args.
        const std::string oldSuffix = udt->typeArgs.empty() ? std::string() : "_" + mangleTypeArgs(udt->typeArgs);
        for (auto& arg : udt->typeArgs) renameTypeInPlace(arg, oldName, newName, skip);
        if (!oldSuffix.empty()) {
            const std::string newSuffix = "_" + mangleTypeArgs(udt->typeArgs);
            if (newSuffix != oldSuffix && udt->name.size() > oldSuffix.size() &&
                udt->name.compare(udt->name.size() - oldSuffix.size(), oldSuffix.size(), oldSuffix) == 0) {
                udt->name = udt->name.substr(0, udt->name.size() - oldSuffix.size()) + newSuffix;
            }
        }
        for (const auto& s : skip) if (udt->name == s) return;
        if (udt->name == oldName) udt->name = newName;
        return;
    }
    if (type->isPointer()) {
        renameTypeInPlace(type->getPointeeType(), oldName, newName, skip);
        return;
    }
    if (type->isReference()) {
        renameTypeInPlace(type->getReferencedType(), oldName, newName, skip);
        return;
    }
    if (type->isNullable()) {
        if (auto nullable = std::dynamic_pointer_cast<NullableType>(type)) {
            renameTypeInPlace(nullable->innerType, oldName, newName, skip);
        }
        return;
    }
}
} // namespace

std::string IncludeStatement::getSourceText() const {
    if (path.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            "Include path is empty",
            "To resolve this:\n1. Ensure the include directive specifies a valid file path",
            getSpan());
        return {};
    }

    const std::string importerPath = getSpan().start.filePath;
    const std::string resolvedPath = resolveSourcePath(path, importerPath);
    std::string sourceCode;
    if (!tryReadSource(resolvedPath, sourceCode) || sourceCode.empty()) {
        const bool isStdPath =
            path.rfind("std/", 0) == 0 || path.rfind("std\\", 0) == 0 ||
            path.rfind("standard/", 0) == 0 || path.rfind("standard\\", 0) == 0;

        std::string hint =
            "To resolve this:\n"
            "1. Verify the file exists at: " + resolvedPath + "\n"
            "2. Check file permissions\n";
        if (isStdPath) {
            hint += "3. 'std/' and 'standard/' resolve against the toolchain root ("
                  + Omniscript::toolchainRoot().string()
                  + "), not the importer; set OMNISCRIPT_ROOT to override\n";
        } else {
            hint += "3. Relative includes resolve against the importing file's directory ("
                  + std::filesystem::path(importerPath).parent_path().string() + ")\n";
        }

        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Failed to read file: '%s' (resolved to '%s')",
                                  path.c_str(), resolvedPath.c_str()),
            hint,
            getSpan());
        return {};
    }
    return sourceCode;
}

std::shared_ptr<Expression> IncludeStatement::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);

    std::vector<std::shared_ptr<Expression>> expressions;
    for (const auto& stmt : getStatements()) {
        if (!stmt) continue;
        if (auto expr = stmt->express(scope)) {
            expressions.push_back(expr);
        }
    }

    auto block = std::make_shared<BlockExpression>(expressions);
    block->setSpan(this->getSpan());
    return block;
}

std::vector<std::shared_ptr<Statement>> IncludeStatement::getStatements() {
    if (path.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            "Include path is empty",
            "To resolve this:\n1. Ensure the include directive specifies a valid file path\n"
            "2. Check for correct file path syntax\n"
            "3. Verify the file exists in the include directory",
            getSpan()
        );
        return {};
    }

    const std::string resolvedPath = resolveSourcePath(path, getSpan().start.filePath);
    std::string sourceCode;
    const bool readOk = tryReadSource(resolvedPath, sourceCode);
    if (!readOk || sourceCode.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Failed to read file: '%s'", path.c_str()),
            Console::formatString(
                "To resolve this:\n"
                "1. Verify the file '%s' exists\n"
                "2. Check file permissions\n"
                "3. Ensure correct file path is provided",
                path.c_str()),
            getSpan()
        );
        return {};
    }

    Lexer lexer(sourceCode, resolvedPath);
    Parser parser(lexer);
    std::vector<std::shared_ptr<Statement>> parsedStatements = parser.parse();

    std::vector<std::shared_ptr<Statement>> finalStatements;

    for (const auto& stmt : parsedStatements) {
        if (auto mod = std::dynamic_pointer_cast<CreateModule>(stmt)) {
            for (const auto& inner : mod->getStatements()) {
                finalStatements.push_back(inner);
            }
        } else {
            finalStatements.push_back(stmt);
        }
    }

    {
        const std::string sourceDir = std::filesystem::path(resolvedPath).parent_path().string();
        extern_support::ExternResolver resolver(extern_support::ResolverConfig{}, sourceDir);
        resolver.expand(finalStatements);
    }

    return finalStatements;
}

std::shared_ptr<Expression> CreateModule::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    DEBUG_LOG();
    DEBUG_LOG("Creating module '" + modulePath + "'.");

    std::vector<std::shared_ptr<Expression>> expressions;
    std::vector<std::shared_ptr<ModuleMemberExpression>> members;

    auto moduleScope = scope;

    // The scope is shared between modules, so a module global is stored under a unique name
    // ("gba.M32"). Its bare name is bound only while this module is being compiled; whatever the
    // bare name meant before is restored on every exit path.
    std::unordered_map<std::string, std::string> moduleGlobals;
    struct BareNames {
        SymbolTableType scope;
        std::vector<std::pair<std::string, decltype(scope->getLocalSymbol(std::string()))>> saved;
        ~BareNames() {
            for (auto it = saved.rbegin(); it != saved.rend(); ++it) {
                scope->restoreLocalSymbol(it->first, it->second);
            }
        }
    } bareNames{moduleScope, {}};

    // Flatten includes so their declarations become direct members of this module.
    // `include` is a textual splice: the included file's bare declarations (fn/struct/class/const/
    // extern) are wrapped as ModuleMembers exactly as if they had been written in this module's
    // body, and nested includes are expanded transitively. A bare NamedStatement used to be pushed
    // through unwrapped and then silently skipped by the `if (!member) continue;` checks below.
    std::vector<std::shared_ptr<Statement>> flattenedStatements;
    std::function<void(const std::vector<std::shared_ptr<Statement>>&, int)> flatten =
        [&](const std::vector<std::shared_ptr<Statement>>& stmts, int depth) {
            for (const auto& stmt : stmts) {
                if (!stmt) continue;
                if (auto include = std::dynamic_pointer_cast<IncludeStatement>(stmt)) {
                    if (depth >= 64) {
                        console.reportError(
                            Console::RUNTIME_ERROR,
                            "Include nesting too deep (cyclic include?)",
                            "To resolve this:\n1. Check for files that include each other\n"
                            "2. Reduce include nesting",
                            include->getSpan());
                        continue;
                    }
                    flatten(include->getStatements(), depth + 1);
                } else if (std::dynamic_pointer_cast<ModuleMember>(stmt)) {
                    flattenedStatements.push_back(stmt);   // already a member
                } else if (auto named = std::dynamic_pointer_cast<NamedStatement>(stmt)) {
                    flattenedStatements.push_back(
                        std::make_shared<ModuleMember>(named->getName(), stmt, MemberModifiers{}));
                } else {
                    flattenedStatements.push_back(stmt);
                }
            }
        };
    flatten(statements, 0);

    // ------------------------------------------------------------------------
    // PASS 1: register every function declaration in moduleScope so that
    // sibling functions and struct methods can find them by bare name.
    //
    // Each FunctionDeclaration is registered under BOTH:
    //   - bare name   ("malloc", "panic")  for intra-module calls
    //   - qualified   ("Mem.malloc")       for external access
    // Externs keep their bare name (no rename) so they keep C linkage.
    // ------------------------------------------------------------------------
    std::vector<std::shared_ptr<FunctionDeclaration>> funcs;
    std::vector<MemberModifiers> funcsModifiers;

    // A module that declares a struct/class of its own name (`module String { struct String {...} }`)
    // has methods registered as "String.<method>". Aliasing externs as "String.<name>" would put an
    // extern (e.g. libc `free`) and the method `String.free` into ONE overload set, and resolving
    // `s.free()` then hard-errors while trying to bind `this` to the extern's `void*` parameter.
    bool hasSameNamedType = false;
    for (const auto& stmt : flattenedStatements) {
        auto m = std::dynamic_pointer_cast<ModuleMember>(stmt);
        if (!m) continue;
        auto v = m->getValue();
        if (auto sp = std::dynamic_pointer_cast<ConstructStructPrototype>(v)) {
            if (sp->getName() == getName()) hasSameNamedType = true;
        } else if (auto cp = std::dynamic_pointer_cast<ConstructClassPrototype>(v)) {
            if (cp->getName() == getName()) hasSameNamedType = true;
        }
    }

    // Rename references to this module's own structs/classes in EVERY function signature
    // (free functions and methods of sibling types), not just a struct's references to itself.
    // Otherwise `fn parseValue(p: Parser*)` keeps the bare name while a local `let p: Parser`
    // is rebound to `Json.Parser`, and the argument no longer binds (types compare by name).
    {
        std::string outerCtx;
        for (size_t i = 0; i + 1 < accessContext.size(); i++) outerCtx += accessContext[i] + ".";
        std::vector<std::pair<std::string, std::string>> typeRenames;
        for (const auto& stmt : flattenedStatements) {
            auto m = std::dynamic_pointer_cast<ModuleMember>(stmt);
            if (!m) continue;
            auto v = m->getValue();
            std::string old;
            if (auto sp = std::dynamic_pointer_cast<ConstructStructPrototype>(v)) old = sp->getName();
            else if (auto cp = std::dynamic_pointer_cast<ConstructClassPrototype>(v)) old = cp->getName();
            if (old.empty() || old.find('.') != std::string::npos) continue;
            const std::string neu = (old == getName()) ? outerCtx + old : outerCtx + getName() + "." + old;
            if (neu != old) typeRenames.emplace_back(old, neu);
        }
        auto renameSig = [&](const std::shared_ptr<FunctionDeclaration>& fn, const std::vector<std::string>& skip) {
            if (!fn || fn->isExtern) return;
            for (auto& param : fn->parameters) {
                std::shared_ptr<Type> t;
                if (auto ps = std::dynamic_pointer_cast<ParameterStatement>(param)) t = ps->getType();
                else if (auto fi = std::dynamic_pointer_cast<FunctionInputExpression>(param)) t = fi->getType();
                for (const auto& [o, n] : typeRenames) renameTypeInPlace(t, o, n, skip);
            }
            for (const auto& [o, n] : typeRenames) renameTypeInPlace(fn->returnType, o, n, skip);
        };
        if (!typeRenames.empty()) {
            for (const auto& stmt : flattenedStatements) {
                auto m = std::dynamic_pointer_cast<ModuleMember>(stmt);
                if (!m) continue;
                auto v = m->getValue();
                if (auto fn = std::dynamic_pointer_cast<FunctionDeclaration>(v)) {
                    renameSig(fn, {});
                } else if (auto sp = std::dynamic_pointer_cast<ConstructStructPrototype>(v)) {
                    std::vector<std::string> skip;
                    for (const auto& tp : sp->getTypeParams()) skip.push_back(tp.first);
                    for (auto& bm : sp->getBody()) {
                        if (auto fn = std::dynamic_pointer_cast<FunctionDeclaration>(bm)) renameSig(fn, skip);
                        else if (auto field = std::dynamic_pointer_cast<ParameterStatement>(bm)) {
                            for (const auto& [o, n] : typeRenames) renameTypeInPlace(field->getType(), o, n, skip);
                        }
                    }
                } else if (auto cp = std::dynamic_pointer_cast<ConstructClassPrototype>(v)) {
                    std::vector<std::string> skip;
                    for (const auto& tp : cp->getTypeParams()) skip.push_back(tp.first);
                    for (auto& cm : cp->getBody()) {
                        if (!cm) continue;
                        if (auto fn = std::dynamic_pointer_cast<FunctionDeclaration>(cm->getValue())) renameSig(fn, skip);
                        else for (const auto& [o, n] : typeRenames) renameTypeInPlace(cm->getType(), o, n, skip);
                    }
                }
            }
        }
    }

    for (const auto& stmt : flattenedStatements) {
        auto member = std::dynamic_pointer_cast<ModuleMember>(stmt);
        if (!member) continue;

        extendContextOf(member->getValue());

        if (auto func = std::dynamic_pointer_cast<FunctionDeclaration>(member->getValue())) {
            DEBUG_LOG(func->toString());

            std::string bareName = func->getName();
            auto funcExpr = reinterprateStatement(func);
            if (!funcExpr) {
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Failed to reinterpret function '%s' in module '%s'",
                                          bareName.c_str(), modulePath.c_str()),
                    "To resolve this:\n1. Check function syntax\n2. Verify its declarations",
                    member->getSpan());
                return nullptr;
            }
            std::string qualifiedName = func->getName();

            // Register under the qualified name (external access).
            const size_t overloadsBefore = moduleScope->getOverloads(qualifiedName).size();
            func->registerInScope(moduleScope);

            // Externs keep their C linkage name, but callers reach them through the module
            // alias (CMath.fabs), so expose the same FunctionExpression under the qualified name too.
            if (func->isExtern && !hasSameNamedType) {
                auto registered = moduleScope->getOverloads(bareName);
                if (!registered.empty()) {
                    std::string ctx;
                    for (size_t i = 0; i + 1 < accessContext.size(); i++) ctx += accessContext[i] + ".";
                    moduleScope->addOverloadable(ctx + getName() + "." + bareName, registered.back(), true);
                }
            }

            // Also expose the SAME FunctionExpression under the bare name for intra-module calls.
            // (Calling registerInScope a second time is a no-op: it returns early once
            // isRegistered is set, so the bare name was never registered. And re-registering would
            // create a second overload with a different mangled name that never gets a body.)
            // Sharing one expression means the body compiled in pass 3 serves both names.
            if (!qualifiedName.empty() && qualifiedName != bareName) {
                auto registered = moduleScope->getOverloads(qualifiedName);
                if (registered.size() > overloadsBefore) {
                    moduleScope->addOverloadable(bareName, registered.back(), true);
                }
            }

            funcs.push_back(func);
        }
    }

    // ------------------------------------------------------------------------
    // PASS 2: express non-function members (structs, classes, constants,
    // nested modules). Function declarations were already registered in pass 1
    // so struct methods can resolve references to sibling functions.
    // ------------------------------------------------------------------------
    for (const auto& stmt : flattenedStatements) {
        DEBUG_LOG(stmt->toString());

        auto member = std::dynamic_pointer_cast<ModuleMember>(stmt);
        if (!member) continue;

        auto val = member->getValue();

        DEBUG_LOG("Handling module member '" + member->toString() + "'.");

        if (auto nestedModule = std::dynamic_pointer_cast<ImportModule>(val)) {
            auto nestedExpr = nestedModule->express(moduleScope);
            if (auto block = std::dynamic_pointer_cast<BlockExpression>(nestedExpr)) {
                for (auto& e : block->values) {
                    expressions.push_back(e);
                }
            } else if (nestedExpr) {
                expressions.push_back(nestedExpr);
            }
            continue;
        }

        if (std::dynamic_pointer_cast<FunctionDeclaration>(val)) {
            funcsModifiers.push_back(member->getModifiers());
            continue;
        }

        // reinterprateStatement renames variables/constants in place ("K" -> "Math.K"), so remember
        // the bare name first. Functions get a bare alias in pass 1; variables need one too, or
        // function bodies (which look up `K`, not `Math.K`) cannot see module-level constants.
        std::string bareVarName;
        if (auto preAssign = std::dynamic_pointer_cast<AssignVariable>(val)) {
            if (!preAssign->isExtern) bareVarName = preAssign->getName();
        }

        auto interpreted = reinterprateStatement(member->getValue());
        if (!interpreted) {
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to reinterpret member '%s' in module '%s'",
                                      member->getName().c_str(), modulePath.c_str()),
                "To resolve this:\n1. Check member syntax\n2. Verify its declarations",
                member->getSpan());
            return nullptr;
        }

        auto memberExprValue = interpreted->express(moduleScope);
        if (!memberExprValue) {
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to evaluate module member '%s' in module '%s'",
                                      member->getName().c_str(), modulePath.c_str()),
                Console::formatString(
                    "To resolve this:\n"
                    "1. Verify member '%s' in module '%s' is correctly defined\n"
                    "2. Check member expression validity\n"
                    "3. Add debug output for member evaluation",
                    member->getName().c_str(), modulePath.c_str()),
                member->getSpan());
            return nullptr;
        }
        expressions.push_back(memberExprValue);

        // Expose the SAME stored value under the bare name for intra-module use (see above).
        if (!bareVarName.empty()) {
            if (auto assigned = std::dynamic_pointer_cast<AssignVariable>(interpreted)) {
                const std::string qualifiedVarName = assigned->getName();
                if (qualifiedVarName != bareVarName) {
                    auto stored = moduleScope->lookup(qualifiedVarName);
                    if (stored.found()) {
                        DEBUG_LOG("[Module] Aliasing '" + qualifiedVarName + "' as '" + bareVarName + "'.");
                        moduleScope->setIrName(qualifiedVarName, qualifiedVarName);
                        moduleGlobals[bareVarName] = qualifiedVarName;
                        bareNames.saved.emplace_back(bareVarName, moduleScope->getLocalSymbol(bareVarName));
                        if (stored.isConstant) {
                            moduleScope->setConstant(bareVarName, stored.value, true);
                        } else {
                            moduleScope->setVariable(bareVarName, stored.value, true);
                        }
                        moduleScope->setIrName(bareVarName, qualifiedVarName);
                    }
                }
            }
        }

        auto memberExpr = std::make_shared<ModuleMemberExpression>(
            member->getName(),
            memberExprValue,
            member->getModifiers()
        );
        members.push_back(memberExpr);
    }

    // ------------------------------------------------------------------------
    // PASS 3: express function bodies now that every declaration exists.
    // ------------------------------------------------------------------------
    for (size_t i = 0; i < funcs.size(); i++) {
        const auto& func = funcs[i];
        auto result = func->express(moduleScope);
        if (!result) {
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Failed to compile function '%s' in module '%s'",
                                      func->getName().c_str(), modulePath.c_str()),
                Console::formatString(
                    "To resolve this:\n"
                    "1. Verify function '%s' in module '%s' is correctly defined\n"
                    "2. Check function body and parameters\n"
                    "3. Add debug output for function compilation",
                    func->getName().c_str(), modulePath.c_str()),
                func->getSpan());
            return nullptr;
        }
        expressions.push_back(result);

        auto memberExpr = std::make_shared<ModuleMemberExpression>(
            result->getName(),
            result,
            funcsModifiers[i]
        );
        members.push_back(memberExpr);
    }

    auto module = std::make_shared<ModuleExpression>(name, members);
    module->globals = moduleGlobals;
    // `module String { struct String {...} }`: the module constant below is stored under the same
    // key as the struct expression and would replace it, leaving `String{}` / `Str.String{}`
    // with a non-callable Module. Keep the struct reachable under a reserved key; Call falls back
    // to it when a type name resolves to a module.
    {
        auto shadowed = scope->get(name);
        if (std::dynamic_pointer_cast<StructExpression>(shadowed) ||
            std::dynamic_pointer_cast<ClassExpression>(shadowed)) {
            scope->setConstant("__struct__" + name, shadowed);
            DEBUG_LOG("[Module] '" + name + "' is also a type: kept its constructor as '__struct__" + name + "'.");
        }
    }
    scope->setConstant(name, module);
    scope->defineModule(modulePath, moduleScope);

    auto block = std::make_shared<BlockExpression>(expressions);
    block->setSpan(this->getSpan());
    return block;
}

std::shared_ptr<Statement> CreateModule::reinterprateStatement(std::shared_ptr<Statement> statement) {
    DEBUG_LOG("Reinterprating statement '" + statement->toString() + "'.");

    // Build the outer context prefix (all accessContext entries except the last).
    // `i + 1 < size()` avoids size_t underflow when accessContext is empty.
    std::string context;
    for (size_t i = 0; i + 1 < accessContext.size(); i++) {
        context += accessContext[i] + ".";
    }

    const std::string moduleName = getName();

    // If a member's name already equals the module name (e.g. `module String { struct String {...} }`),
    // don't double it. Otherwise `String` becomes `String.String`, which breaks method lookup on `this`.
    auto makeName = [&](const std::string& oldName) -> std::string {
        if (oldName == moduleName) return context + oldName;
        return context + moduleName + "." + oldName;
    };

    if (auto assignment = std::dynamic_pointer_cast<AssignVariable>(statement)) {
        // Module-level variables get a unique, module-qualified name so that two modules can
        // declare the same global. CreateModule::express binds the bare name while the module
        // is being compiled. Externs keep their C linkage name.
        if (!assignment->isExtern) {
            const std::string newName = context + moduleName + "." + assignment->getName();
            assignment->rename(newName);
        }
        return assignment;
    }

    if (auto function = std::dynamic_pointer_cast<FunctionDeclaration>(statement)) {
        // Extern functions keep their raw C linkage name (malloc, free, ...).
        if (!function->isExtern) {
            std::string oldName = function->getName();
            auto dotPos = oldName.find('.');
            std::string structPrefix = (dotPos == std::string::npos) ? "" : oldName.substr(0, dotPos);
            if (!structPrefix.empty() && structPrefix == moduleName) {
                function->setName(context + oldName);
            } else {
                function->setName(context + moduleName + "." + oldName);
            }
        }
        return function;
    }

    if (auto structDeclr = std::dynamic_pointer_cast<ConstructStructPrototype>(statement)) {
        std::string oldName = structDeclr->getName();
        std::string newName = makeName(oldName);
        structDeclr->setName(newName);
        std::vector<std::string> skip;
        for (const auto& tp : structDeclr->getTypeParams()) skip.push_back(tp.first);

        // Rename methods + their signature types:
        //   `Buffer.clear` -> `<newName>.clear`
        //   `out: Buffer*` -> `out: <newName>*`
        for (auto& member : structDeclr->getBody()) {
            if (auto method = std::dynamic_pointer_cast<FunctionDeclaration>(member)) {
                std::string mName = method->getName();
                if (mName.rfind(oldName + ".", 0) == 0) {
                    std::string suffix = mName.substr(oldName.length() + 1);
                    method->setName(newName + "." + suffix);
                }

                // NEW: rename self-referencing types in method signatures.
                for (auto& param : method->parameters) {
                    if (auto stmt = std::dynamic_pointer_cast<ParameterStatement>(param)) {
                        renameTypeInPlace(stmt->getType(), oldName, newName, skip);
                    } else if (auto expr = std::dynamic_pointer_cast<FunctionInputExpression>(param)) {
                        renameTypeInPlace(expr->getType(), oldName, newName, skip);
                    }
                }
                renameTypeInPlace(method->returnType, oldName, newName, skip);
            }
        }
        return structDeclr;
    }

    if (auto classDeclr = std::dynamic_pointer_cast<ConstructClassPrototype>(statement)) {
        std::string oldName = classDeclr->getName();
        std::string newName = makeName(oldName);
        classDeclr->setName(newName);
        std::vector<std::string> skip;
        for (const auto& tp : classDeclr->getTypeParams()) skip.push_back(tp.first);

        // Class bodies store ClassMember wrappers; unwrap to reach FunctionDeclaration.
        for (auto& classMember : classDeclr->getBody()) {
            if (!classMember) continue;
            auto method = std::dynamic_pointer_cast<FunctionDeclaration>(classMember->getValue());
            if (!method) continue;

            std::string mName = method->getName();
            if (mName.rfind(oldName + ".", 0) == 0) {
                std::string suffix = mName.substr(oldName.length() + 1);
                method->setName(newName + "." + suffix);
            }

            // NEW: rename self-referencing types in method signatures.
            for (auto& param : method->parameters) {
                if (auto stmt = std::dynamic_pointer_cast<ParameterStatement>(param)) {
                    renameTypeInPlace(stmt->getType(), oldName, newName, skip);
                } else if (auto expr = std::dynamic_pointer_cast<FunctionInputExpression>(param)) {
                    renameTypeInPlace(expr->getType(), oldName, newName, skip);
                }
            }
            renameTypeInPlace(method->returnType, oldName, newName, skip);
        }
        return classDeclr;
    }

    console.reportError(
        Console::RUNTIME_ERROR,
        Console::formatString("Invalid statement type for reinterpretation: '%s'",
                              statement->toString().c_str()),
        Console::formatString(
            "To resolve this:\n"
            "1. Ensure statement '%s' is a valid module member\n"
            "2. Check for supported statement types (assignment, function, struct, class)\n"
            "3. Verify statement syntax",
            statement->toString().c_str()),
        statement->getSpan()
    );
    return nullptr;
}

namespace {

std::string lastComponent(const std::string& dotted) {
    const auto p = dotted.find_last_of('.');
    return p == std::string::npos ? dotted : dotted.substr(p + 1);
}

bool equalsIgnoreCase(const std::string& a, const std::string& b) {
    if (a.size() != b.size()) return false;
    for (size_t i = 0; i < a.size(); ++i) {
        if (std::tolower(static_cast<unsigned char>(a[i])) != std::tolower(static_cast<unsigned char>(b[i]))) return false;
    }
    return true;
}

struct LoadGuard {
    ModuleResolver& resolver;
    ModuleId id;
    ~LoadGuard() { resolver.endLoad(id); }
};

bool collectDeclarations(const std::vector<std::shared_ptr<Statement>>& stmts,
                         std::vector<std::shared_ptr<Statement>>& out, std::string& bad,
                         SymbolTableType scope,
                         std::vector<std::shared_ptr<Expression>>& importExprs) {
    for (const auto& stmt : stmts) {
        if (!stmt) continue;
        // `extern "x.h" { }` is already expanded: its declarations follow it and the block itself does nothing.
        if (auto header = std::dynamic_pointer_cast<ExternHeaderBlock>(stmt); header && header->resolved) continue;
        if (auto inc = std::dynamic_pointer_cast<IncludeStatement>(stmt)) {
            if (!collectDeclarations(inc->getStatements(), out, bad, scope, importExprs)) return false;
        } else if (auto imp = std::dynamic_pointer_cast<ImportModule>(stmt)) {
            // A module import is a directive, not a declaration. Express it so its
            // names (Core, CMem, ...) land in `scope`, then drop it. This handles
            // `module X = import "Y";` statements that arrive via an `include`d file —
            // without this case, they'd fail the "not a declaration" check below.
            //
            // The returned expressions (extern declarations, module functions) MUST be kept and
            // code-generated with the importing module; dropping them leaves e.g. `CMem.realloc`
            // type-checked but never declared in the IR.
            if (auto expr = imp->express(scope)) {
                if (auto impBlock = std::dynamic_pointer_cast<BlockExpression>(expr)) {
                    for (auto& e : impBlock->values) importExprs.push_back(e);
                } else {
                    importExprs.push_back(expr);
                }
            }
        } else if (auto block = std::dynamic_pointer_cast<BlockStatement>(stmt)) {
            if (!collectDeclarations(block->statements, out, bad, scope, importExprs)) return false;
        } else if (std::dynamic_pointer_cast<NamedStatement>(stmt)) {
            out.push_back(stmt);
        } else {
            bad = stmt->toString();
            return false;
        }
    }
    return true;
}

struct LoadedModuleInfo {
    std::string name;
    std::string prefix;
    bool flattened;
    bool sameNamedType = false;   // `module String { struct String {...} }`
};

// alias-qualified type name -> canonical (originally registered) type name
std::unordered_map<std::string, std::string>& typeAliases() {
    static std::unordered_map<std::string, std::string> m;
    return m;
}

// Re-registers everything a loaded module put in `scope` under the names a fresh load with the
// new alias would have produced. The SAME expression/type objects are shared, never copied.
void aliasLoadedModule(SymbolTableType scope, const LoadedModuleInfo& info, const std::string& newPrefix) {
    const std::string& oldPrefix = info.prefix;               // e.g. "String."
    if (oldPrefix.empty() || oldPrefix == newPrefix) return;
    const std::string oldSelf = oldPrefix.substr(0, oldPrefix.size() - 1);   // "String"
    const size_t ctxLen = oldPrefix.size() > info.name.size() + 1
                        ? oldPrefix.size() - info.name.size() - 1 : 0;       // "" or "std."

    // Old key -> every new key a fresh load under the alias could have produced.
    auto newNamesFor = [&](const std::string& k) {
        std::vector<std::string> out;
        if (k.rfind(oldPrefix, 0) == 0)                       // Math.sqrt -> M.sqrt
            out.push_back(newPrefix + k.substr(oldPrefix.size()));
        if (info.sameNamedType && (k == oldSelf || k.rfind(oldSelf + ".", 0) == 0))
            out.push_back(newPrefix + k.substr(ctxLen));      // String.cstr -> Str.String.cstr
        return out;   // both forms: methods and free functions can't be told apart by name
    };

    for (const auto& k : scope->getAllSymbolNames(false)) {
        for (const auto& nn : newNamesFor(k)) {
            auto found = scope->lookup(k);
            if (!found.found()) continue;
            if (found.isOverloadSet()) {
                if (!scope->getOverloads(nn).empty()) continue;           // already aliased
                for (const auto& o : found.overloads) scope->addOverloadable(nn, o, true);
            } else if (found.isConstantValue()) {
                scope->setConstant(nn, found.value, true);
                scope->setIrName(nn, found.irName);
            } else if (found.isVariable()) {
                scope->setVariable(nn, found.value, true);
                scope->setIrName(nn, found.irName);
            }
            DEBUG_LOG("[Alias] " + k + " -> " + nn);
        }
    }
    for (const auto& k : scope->getAllTypeNames(false)) {
        for (const auto& nn : newNamesFor(k)) {
            if (scope->getType(nn)) continue;
            scope->addType(nn, scope->getType(k), true);
            typeAliases()[nn] = k;
            DEBUG_LOG("[Alias] type " + k + " -> " + nn);
        }
    }
}

std::unordered_map<std::string, LoadedModuleInfo>& loadedModules() {
    static std::unordered_map<std::string, LoadedModuleInfo> loaded;
    return loaded;
}

bool bindMember(SymbolTableType scope, const std::string& prefix,
                const std::string& original, const std::string& alias) {
    const std::string qualified = prefix + original;
    bool bound = false;
    auto found = scope->lookup(qualified);
    if (found.found() && found.isPublic) {
        if (found.isOverloadSet()) {
            for (const auto& overload : found.overloads) scope->addOverloadable(alias, overload, true);
            bound = true;
        } else if (found.isConstantValue()) {
            bound = scope->setConstant(alias, found.value, true);
            scope->setIrName(alias, found.irName);
        } else if (found.isVariable()) {
            bound = scope->setVariable(alias, found.value, true);
            scope->setIrName(alias, found.irName);
        }
    }
    if (auto type = scope->getType(qualified)) {
        scope->addType(alias, type, true);
        bound = true;
    }
    return bound;
}

bool bindImportedNames(SymbolTableType scope, const ImportModule& imp, const std::string& moduleName,
                       const std::string& prefix, const FileSpan& span) {
    auto moduleExpr = std::dynamic_pointer_cast<ModuleExpression>(scope->get(moduleName));
    auto memberNamed = [&](const std::string& original) -> std::shared_ptr<ModuleMemberExpression> {
        if (!moduleExpr) return nullptr;
        for (const auto& m : moduleExpr->members)
            if (m && (m->getName() == original || m->getName() == prefix + original)) return m;
        return nullptr;
    };
    auto stripPrefix = [&](const std::string& n) {
        return n.rfind(prefix, 0) == 0 ? n.substr(prefix.size()) : n;
    };

    if (!imp.importedAliases.empty()) {
        for (const auto& [aliasName, originalName] : imp.importedAliases) {
            auto member = memberNamed(originalName);
            if (member && member->isPrivate()) {
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Member '%s' of module '%s' is private.", originalName.c_str(), moduleName.c_str()),
                    "To resolve this:\n1. Make the member public in the module\n2. Import a different member",
                    span);
                return false;
            }
            if (!bindMember(scope, prefix, originalName, aliasName)) {
                std::string available;
                if (moduleExpr) {
                    for (const auto& m : moduleExpr->members)
                        if (m && !m->isPrivate()) available += "\n  " + stripPrefix(m->getName());
                }
                console.reportError(
                    Console::RUNTIME_ERROR,
                    Console::formatString("Module '%s' has no member '%s'.", moduleName.c_str(), originalName.c_str()),
                    "Public members:" + available + "\n\nTo resolve this:\n1. Check the member name and its casing",
                    span);
                return false;
            }
        }
        return true;
    }

    if (imp.importAll) {
        if (!moduleExpr) {
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Cannot enumerate the members of module '%s' for a wildcard import.", moduleName.c_str()),
                "To resolve this:\n1. Import the module by name instead of with '*'",
                span);
            return false;
        }
        for (const auto& m : moduleExpr->members) {
            if (!m || m->isPrivate()) continue;
            const std::string original = stripPrefix(m->getName());
            bindMember(scope, prefix, original, original);
        }
    }
    return true;
}

} // namespace

std::shared_ptr<Expression> ImportModule::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    if (path.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            "Module path is empty",
            "To resolve this:\n1. Ensure the import directive specifies a valid module path\n"
            "2. Check for correct module path syntax\n"
            "3. Verify the module file exists",
            getSpan()
        );
        return nullptr;
    }

    // A path with a directory separator or a `.os` suffix is always a file path.
    const bool pathLooksLikeFile =
        path.find('/') != std::string::npos ||
        path.find('\\') != std::string::npos ||
        (path.size() > 3 && path.compare(path.size() - 3, 3, ".os") == 0);

    ModuleRequest request;
    request.name = path;
    request.isPath = isPathImport || pathLooksLikeFile;
    request.quoted = isPathImport || moduleName.empty();   // a string literal (the parser sets moduleName only for dotted names)
    request.importerFile = getSpan().start.filePath;

    ModuleResolver& resolver = ModuleResolver::global();
    ResolveResult found = resolver.resolve(request);
    if (!found.module) {
        std::string tried;
        for (const auto& line : found.tried) tried += "\n" + line;
        console.reportError(
            Console::RUNTIME_ERROR,
            found.error.empty() ? Console::formatString("Module '%s' not found.", path.c_str()) : found.error,
            "Searched:" + tried + "\n\nTo resolve this:\n"
            "1. Check the module name (e.g. 'std.console', 'std.vulkan')\n"
            "2. Use a quoted path for a file: import \"./helpers.os\";\n"
            "3. Check that the module file exists at one of the locations above",
            getSpan()
        );
        return nullptr;
    }
    const ResolvedModule& resolved = *found.module;

    if (resolved.sourceText.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Module file is empty: '%s'", resolved.displayPath.c_str()),
            "To resolve this:\n1. Ensure the module file has content\n2. Check file permissions",
            getSpan()
        );
        return nullptr;
    }

    if (!resolver.beginLoad(resolved.id)) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Circular import of module '%s'.", resolved.id.toString().c_str()),
            "To resolve this:\n1. Move the shared declarations into a third module\n2. Remove one of the imports in the cycle",
            getSpan()
        );
        return nullptr;
    }
    LoadGuard guard{resolver, resolved.id};

    const std::string registryKey = resolved.id.registryKey();
    {
        auto cached = loadedModules().find(registryKey);
        bool sameScope = false;
        if (cached != loadedModules().end() && scope->moduleExists(registryKey)) {
            auto registered = scope->getModuleByPath(registryKey);
            sameScope = registered && &*registered == &*scope;
        }
        if (sameScope && (!cached->second.flattened || importAll)) {
            const LoadedModuleInfo info = cached->second;
            if (!info.flattened) {
                if (!alias.empty() && alias != info.name) {
                    if (auto existing = scope->get(info.name)) scope->setConstant(alias, existing);

                    // Same prefix computation the fresh-load path uses (setName + extendContextOf).
                    auto probe = std::make_shared<CreateModule>(alias, std::vector<std::shared_ptr<Statement>>{});
                    probe->setSpan(this->getSpan());
                    extendContextOf(probe);
                    aliasLoadedModule(scope, info, probe->qualifiedPrefix());
                }
                if ((importAll || !importedAliases.empty()) &&
                    !bindImportedNames(scope, *this, info.name, info.prefix, getSpan())) {
                    return nullptr;
                }
            }
            std::vector<std::shared_ptr<Expression>> nothing;
            auto block = std::make_shared<BlockExpression>(nothing);
            block->setSpan(this->getSpan());
            return block;
        }
    }

    Lexer lexer(resolved.sourceText, resolved.displayPath);
    Parser parser(lexer);
    std::vector<std::shared_ptr<Statement>> statements = parser.parse();

    const std::string wanted = lastComponent(moduleName);
    std::vector<std::shared_ptr<CreateModule>> declared;
    for (const auto& stmt : statements) {
        DEBUG_LOG("[ImportModule] Found statement '" + stmt->toString() + "' in file '" + resolved.displayPath + "'.");
        if (auto cm = std::dynamic_pointer_cast<CreateModule>(stmt)) declared.push_back(cm);
    }

    std::shared_ptr<CreateModule> createModule;
    for (const auto& cm : declared) {
        if (moduleName.empty() || equalsIgnoreCase(cm->getName(), wanted)) { createModule = cm; break; }
    }
    if (!createModule && declared.size() == 1) createModule = declared.front();

    if (!createModule && !declared.empty()) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Module '%s' not found in file '%s'", moduleName.c_str(), resolved.displayPath.c_str()),
            Console::formatString("To resolve this:\n1. Verify module '%s' is defined in file '%s'\n"
                                  "2. Check for correct module name", moduleName.c_str(), resolved.displayPath.c_str()),
            getSpan()
        );
        return nullptr;
    }

    // Expressions produced by nested imports (`module CMath = import ...;` inside this file).
    // They must be code-generated with the module, or their externs never reach the IR.
    std::vector<std::shared_ptr<Expression>> nestedImportExprs;

    if (!createModule) {
        {
            const std::string sourceDir = std::filesystem::path(resolved.displayPath).parent_path().string();
            extern_support::ExternResolver externs(extern_support::ResolverConfig{}, sourceDir);
            externs.expand(statements);
        }

        std::vector<std::shared_ptr<Statement>> remainingStatements;
        for (auto& stmt : statements) {
            if (!stmt) continue;
            if (auto imp = std::dynamic_pointer_cast<ImportModule>(stmt)) {
                if (auto nested = imp->express(scope)) {
                    if (auto nestedBlock = std::dynamic_pointer_cast<BlockExpression>(nested)) {
                        for (auto& e : nestedBlock->values) nestedImportExprs.push_back(e);
                    } else {
                        nestedImportExprs.push_back(nested);
                    }
                }
                continue;
            }
            remainingStatements.push_back(stmt);
        }
        statements = std::move(remainingStatements);

        std::vector<std::shared_ptr<Statement>> declarations;
        std::string bad;
        if (!collectDeclarations(statements, declarations, bad, scope, nestedImportExprs)) {
            console.reportError(
                Console::RUNTIME_ERROR,
                Console::formatString("Module file '%s' has a top-level statement that is not a declaration: %s",
                                      resolved.displayPath.c_str(), bad.c_str()),
                "To resolve this:\n1. Module files may only contain declarations (fn, const, struct, class, extern, include)\n"
                "2. Move executable statements into a function",
                getSpan()
            );
            return nullptr;
        }

        if (importAll) {
            std::vector<std::shared_ptr<Expression>> expressions = nestedImportExprs;
            for (const auto& decl : declarations) {
                if (auto expr = decl->express(scope)) expressions.push_back(expr);
            }
            scope->defineModule(registryKey, scope);
            loadedModules()[registryKey] = LoadedModuleInfo{"", "", true};
            auto block = std::make_shared<BlockExpression>(expressions);
            block->setSpan(this->getSpan());
            return block;
        }

        std::vector<std::shared_ptr<Statement>> members;
        for (const auto& decl : declarations) {
            auto named = std::dynamic_pointer_cast<NamedStatement>(decl);
            members.push_back(std::make_shared<ModuleMember>(named->getName(), decl, MemberModifiers{}));
        }

        std::string implicitName = !alias.empty() ? alias
                                 : !moduleName.empty() ? wanted
                                 : std::filesystem::path(resolved.displayPath).stem().string();
        createModule = std::make_shared<CreateModule>(implicitName, members);
        createModule->setSpan(this->getSpan());
    }

    if (!alias.empty()) createModule->setName(alias);
    extendContextOf(createModule);
    createModule->setPath(resolved.displayPath);

    auto mod = createModule->express(scope);
    if (!mod) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Invalid module '%s': not a ModuleExpression", createModule->getName().c_str()),
            Console::formatString(
                "To resolve this:\n"
                "1. Verify module '%s' contains valid expressions\n"
                "2. Check module body for errors\n"
                "3. Add debug output for module evaluation",
                createModule->getName().c_str()),
            createModule->getSpan()
        );
        return nullptr;
    }

    // Emit nested-import declarations (externs etc.) ahead of this module's own members.
    if (!nestedImportExprs.empty()) {
        if (auto modBlock = std::dynamic_pointer_cast<BlockExpression>(mod)) {
            modBlock->values.insert(modBlock->values.begin(), nestedImportExprs.begin(), nestedImportExprs.end());
        }
    }

    scope->defineModule(registryKey, scope);
    {
        const std::string q = createModule->qualifiedPrefix();   // e.g. "String."
        const bool same = q.size() > 1 && static_cast<bool>(scope->getType(q.substr(0, q.size() - 1)));
        loadedModules()[registryKey] = LoadedModuleInfo{createModule->getName(), q, false, same};
    }
    if (importAll || !importedAliases.empty()) {
        if (!bindImportedNames(scope, *this, createModule->getName(), createModule->qualifiedPrefix(), getSpan())) {
            return nullptr;
        }
    }

    mod->setSpan(this->getSpan());
    return mod;
}

std::string canonicalTypeName(const std::string& name) {
    auto it = typeAliases().find(name);
    return it == typeAliases().end() ? name : it->second;
}

std::vector<std::string> ImportModule::splitModulePath(const std::string& path) {
    std::vector<std::string> components;
    size_t start = 0;
    size_t end = path.find('.');

    while (end != std::string::npos) {
        components.push_back(path.substr(start, end - start));
        start = end + 1;
        end = path.find('.', start);
    }

    components.push_back(path.substr(start));
    return components;
}

std::shared_ptr<SymbolTableType> ImportModule::resolveModulePath(SymbolTableType scope, const std::vector<std::string>& modulePathComponents) {
    return nullptr;
}

std::shared_ptr<Expression> ModuleMember::express(SymbolTableType scope) {
    setSpanFromPosition(span.start.line, span.start.col, span.start.filePath);
    if (auto assignment = std::dynamic_pointer_cast<Assignment>(value)) {
        assignment->setGlobalVisibilityTo(true);
    }
    auto val = value->express(scope);
    if (!val) {
        console.reportError(
            Console::RUNTIME_ERROR,
            Console::formatString("Failed to evaluate module member '%s'", getName().c_str()),
            Console::formatString(
                "To resolve this:\n"
                "1. Verify member '%s' expression is valid\n"
                "2. Check member type and initialization\n"
                "3. Add debug output for member evaluation",
                getName().c_str()),
            getSpan()
        );
        return nullptr;
    }
    val->setSpan(this->getSpan());
    return val;
}

} // namespace Omniscript