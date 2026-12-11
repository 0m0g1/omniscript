// ParseFunctions.cpp
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/ControlFlowStatements.h>
#include <omniscript/Statements/AccessStatements.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/AssignmentAndGetterStatements.h>
#include <omniscript/Statements/ExternHeaderBlock.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Lexer.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/Types/Types.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Target/LibraryPaths.h>
#include <omniscript/Semantic/GenericInstantiator.h>

#include <algorithm>
#include <cctype>
#include <filesystem>

namespace Omniscript {

// Expression-bodied short lambda `(x: int) => x + 1`. The typed `let` sets the hint to the declared function type
// (ParseAssignments.cpp); checkIfLambdaExpression sets g_lambdaExprForm when it decides the lambda has no block;
// parseFunctionDeclaration consumes both.
std::shared_ptr<FunctionType> g_lambdaExprHint;
bool g_lambdaExprForm = false;
std::string g_lastParentInitName;   // set by the last `constructor(...) : Parent(args)` parsed; parseClass validates and clears it
// `Type can as T { body }` (short form): set by the parser right before parseLambdaFunction. parseFunctionDeclaration then
// takes no parameter list, no `=>`, and uses this as the return type. Consumed (cleared) on entry.
std::shared_ptr<Type> g_canAsShortReturn;
bool g_canAsNoParams = false;   // set by the parser for the full form `can as T () => T { }`: the parameter list must be empty
bool g_lambdaExprBuilt = false;   // set when an expression-bodied lambda was just parsed (the typed let must not retype its body)

static std::string spellConstraintForName(const std::vector<std::string>& parts); // defined below

namespace {

// True for paths that name a C/C++ header (case-insensitive extension check).
bool looksLikeCHeader(const std::string& path) {
    static const char* const exts[] = { ".h", ".hpp", ".hxx", ".h++", ".hh", ".inl", ".ipp", nullptr };
    std::string lower = path;
    std::transform(lower.begin(), lower.end(), lower.begin(),
                   [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    for (int i = 0; exts[i]; ++i) {
        const std::size_t n = std::char_traits<char>::length(exts[i]);
        if (lower.size() >= n && lower.compare(lower.size() - n, n, exts[i]) == 0) return true;
    }
    return false;
}

// A package ships its own headers and libraries, so a relative extern path written inside a package is looked up
// next to the declaring file, then in the package root (the folder with omni.json). Anything not found there, and
// bare library names such as "kernel32.dll", are returned unchanged for the usual search.
std::string resolvePackagePath(const std::string& path, const std::string& declaringFile, bool isHeader) {
    namespace fs = std::filesystem;
    const fs::path given(path);
    if (declaringFile.empty() || given.is_absolute()) return path;
    if (!isHeader && path.find_first_of("/\\") == std::string::npos) return path;

    std::error_code ec;
    const fs::path fileDir = fs::absolute(declaringFile, ec).parent_path();
    if (ec) return path;
    for (fs::path root = fileDir; !root.empty(); root = root.parent_path()) {
        if (fs::is_regular_file(root / "omni.json", ec)) {
            for (const fs::path& base : {fileDir, root}) {
                const fs::path candidate = base / given;
                if (fs::is_regular_file(candidate, ec)) return candidate.lexically_normal().generic_string();
            }
            break;
        }
        if (root == root.parent_path()) break;
    }
    return path;
}

} // anonymous namespace

std::shared_ptr<Statement> Parser::parseExternFunction() {
    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();
    
    eat(TokenTypes::Extern, [&]() {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Start extern declaration with 'extern' keyword\n"
            "2. Check for correct syntax\n"
            "3. Expected token: 'extern', found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected 'extern' keyword, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
    });
    
    LibraryPaths libraryPaths;
    std::vector<std::string> paths;
    bool sawLinkage = false;

    // Parse first path
    if (currentToken.getType() != TokenTypes::StringLiteral) {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Provide a valid library path as a string literal\n"
            "2. Check extern declaration syntax\n"
            "3. Expected token: string literal, found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected string literal for library path, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
        return nullptr;
    }
    paths.push_back(currentToken.getValue());
    eat(TokenTypes::StringLiteral);

    // Parse additional paths
    while (currentToken.getType() == TokenTypes::Comma) {
        eat(TokenTypes::Comma);
        if (currentToken.getType() != TokenTypes::StringLiteral) {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide a valid library path as a string literal after comma\n"
                "2. Check extern declaration syntax\n"
                "3. Expected token: string literal, found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                Console::formatString("Expected string literal for library path, found '%s'", 
                    getTokenTypeName(currentToken.getType()).c_str()),
                suggestion,
                span
            );
            return nullptr;
        }
        paths.push_back(currentToken.getValue());
        eat(TokenTypes::StringLiteral);
    }

    // Classify and assign paths
    auto classifyPath = [](const std::string& path) -> std::pair<std::string, std::string> {
        // Language-linkage specifiers - not library paths.
        if (path == "C" || path == "C++" || path == "c" || path == "c++") {
            return {"linkage", "linkage"};
        }

        std::string lowerPath = path;
        std::transform(lowerPath.begin(), lowerPath.end(), lowerPath.begin(), ::tolower);

        // Shared libraries are classified by their extension alone. Substring hints ("win", "mac", ...) used to
        // win over the extension, so "libfoo-darwin.dylib" (contains "win") or "libwinpthread.so" were filed under
        // the wrong platform and silently dropped. A versioned ELF name (libfoo.so.1, libfoo.so.1.2.3) is shared too.
        auto isVersionedSo = [&]() {
            const std::size_t p = lowerPath.rfind(".so.");
            if (p == std::string::npos) return false;
            const std::string tail = lowerPath.substr(p + 4);
            return !tail.empty() && tail.find_first_not_of("0123456789.") == std::string::npos;
        };

        if (lowerPath.ends_with(".dll"))                    return {"windows", "dynamic"};
        if (lowerPath.ends_with(".dylib"))                  return {"macos",   "dylib"};
        if (lowerPath.ends_with(".so") || isVersionedSo())  return {"linux",   "shared"};

        std::string libType = (lowerPath.ends_with(".a") || lowerPath.ends_with(".lib")) ? "static" : "extensionless";

        // Static libraries (and bare names) carry no platform in the extension: use hints in the path.
        // "darwin" is tested before "win" because it contains it. ".lib" and ".dll.a" (MinGW import library)
        // only exist for Windows.
        std::string platform = "generic";
        if (lowerPath.find("mac") != std::string::npos ||
            lowerPath.find("darwin") != std::string::npos ||
            lowerPath.find("osx") != std::string::npos) {
            platform = "macos";
        }
        else if (lowerPath.find("win") != std::string::npos ||
                 lowerPath.find("mingw") != std::string::npos ||
                 lowerPath.ends_with(".lib") || lowerPath.ends_with(".dll.a") ||
                 lowerPath == "kernel32" || lowerPath == "user32") {
            platform = "windows";
        }
        else if (lowerPath.find("linux") != std::string::npos ||
                 lowerPath.find("unix") != std::string::npos ||
                 lowerPath == "glfw" || lowerPath == "x11") {
            platform = "linux";
        }

        return {platform, libType};
    };


    // Assigns library strings (dll/so/dylib/a/lib) to the matching LibraryPaths slots.
    auto assignLibraryPaths = [&](const std::vector<std::string>& libs, LibraryPaths& out) {
    
    for (const auto& written : libs) {
        // Classify what was written: the folders above a package must not decide the platform.
        auto [platform, libType] = classifyPath(written);
        const std::string path = resolvePackagePath(written, startToken.getFilePath(), false);

        if (platform == "linkage") {
            sawLinkage = true;
            continue;  // C/C++ linkage specifier, not a library path
        }

        if (libType == "extensionless") {
            if (out.genericDynamic.empty()) {
                out.genericDynamic = path;
            }
        } else if (platform == "windows") {
            if (libType == "dynamic") {
                if (out.windowsDynamic.empty()) out.windowsDynamic = path;
            } else if (libType == "static") {
                if (out.windowsStatic.empty()) out.windowsStatic = path;
            }
        } else if (platform == "linux") {
            if (libType == "shared") {
                if (out.linuxShared.empty()) out.linuxShared = path;
            } else if (libType == "static") {
                if (out.linuxStatic.empty()) out.linuxStatic = path;
            }
        } else if (platform == "macos") {
            if (libType == "dylib") {
                if (out.macosShared.empty()) out.macosShared = path;
            } else if (libType == "static") {
                if (out.macosStatic.empty()) out.macosStatic = path;
            }
        } else {
            if ((libType == "dynamic" || libType == "shared" || libType == "dylib" || libType == "extensionless")
                && out.genericDynamic.empty()) {
                out.genericDynamic = path;
            }
            if (libType == "static" && out.genericStatic.empty()) {
                out.genericStatic = path;
            }
        }
    }

    };

    // FFI header import:  extern "mylib.h" { }
    // If any collected path is a C/C++ header and a '{' follows, produce an
    // ExternHeaderBlock. ExternResolver::expand() later parses the header and
    // splices the generated declarations in (so the body here is ignored).
    // 'extern "C" fn printf(...)' is unaffected: "C" is not a header path.
    if (currentToken.getType() == TokenTypes::LeftBrace &&
        std::any_of(paths.begin(), paths.end(), [](const std::string& p) { return looksLikeCHeader(p); })) {
        auto headerBlock = std::make_shared<ExternHeaderBlock>();
        // Only header strings are headers; dll/so/dylib/a/lib strings are explicit library paths
        // that must override the stem-derived names for every generated declaration.
        std::vector<std::string> libStrings;
        for (const auto& p : paths) {
            const bool isHeader = looksLikeCHeader(p);
            const std::string resolved = resolvePackagePath(p, startToken.getFilePath(), isHeader);
            if (isHeader) headerBlock->headerPaths.push_back(resolved);
            else libStrings.push_back(resolved);
        }
        headerBlock->libraryPaths = libStrings;   // ExternHeaderBlock::libraryPaths is a vector of path strings

        eat(TokenTypes::LeftBrace);
        int depth = 1;                                   // skip a balanced body
        while (depth > 0 && currentToken.getType() != TokenTypes::EOI) {
            if (currentToken.getType() == TokenTypes::LeftBrace)       ++depth;
            else if (currentToken.getType() == TokenTypes::RightBrace) { if (--depth == 0) break; }
            eat(currentToken.getType());
        }
        eat(TokenTypes::RightBrace);

        span.end.line     = previousToken.getLine();
        span.end.col      = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();

        headerBlock->setPosition(startToken, currentToken);
        headerBlock->setSpan(span);
        return headerBlock;
    }

    assignLibraryPaths(paths, libraryPaths);

    if (!sawLinkage &&
        libraryPaths.genericDynamic.empty() && libraryPaths.genericStatic.empty() &&
        libraryPaths.windowsDynamic.empty() && libraryPaths.windowsStatic.empty() &&
        libraryPaths.linuxShared.empty() && libraryPaths.linuxStatic.empty() &&
        libraryPaths.macosShared.empty() && libraryPaths.macosStatic.empty()) {
        console.reportError(
            Console::SYNTAX_ERROR,
            "No valid library paths found in extern declaration",
            "To resolve this:\n1. Provide at least one valid library path\n2. Ensure paths are string literals\n3. Check for supported extensions (.dll, .so, .dylib, .a, .lib)",
            span
        );
        return nullptr;
    }

    if (currentToken.getType() == TokenTypes::Function) {
        eat(TokenTypes::Function);
        std::string functionName = currentToken.getValue();
        eat(TokenTypes::Identifier, [&]() {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide a valid function name after 'fn'\n"
                "2. Check extern function syntax\n"
                "3. Expected token: identifier, found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                expectedIdentifierMessage("function name"),
                suggestion,
                errorSpanAtCurrentToken()
            );
        });

        auto function = std::dynamic_pointer_cast<FunctionDeclaration>(
            parseLambdaFunction(functionName));
        if (!function) {
            console.reportError(
                Console::SYNTAX_ERROR,
                "Failed to parse extern function declaration",
                "To resolve this:\n1. Verify lambda function syntax\n2. Check parameter and return type syntax\n3. Ensure proper function body",
                span
            );
            return nullptr;
        }
        
        function->isExtern = true;
        function->libraryPaths = libraryPaths;
        function->externName = functionName;
        function->setPosition(startToken, currentToken);
        function->setSpan(span);

        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();

        return function;

    } else if (currentToken.getType() == TokenTypes::Let || currentToken.getType() == TokenTypes::Const) {
        auto assignment = std::dynamic_pointer_cast<AssignVariable>(parseAssignment());
        if (!assignment) {
            console.reportError(
                Console::SYNTAX_ERROR,
                "Invalid assignment after let/const in extern declaration",
                "To resolve this:\n1. Verify assignment syntax\n2. Check for valid variable declaration\n3. Ensure proper initialization",
                span
            );
            return nullptr;
        }
        assignment->isExtern = true;
        assignment->externName = assignment->getName();
        assignment->libraryPaths.windowsDynamic  = libraryPaths.windowsDynamic;   // e.g., "lib/foo.dll"
        assignment->libraryPaths.windowsStatic   = libraryPaths.windowsStatic;    // e.g., "lib/foo.lib"
        assignment->libraryPaths.linuxShared     = libraryPaths.linuxShared;      // e.g., "libfoo.so"
        assignment->libraryPaths.linuxStatic     = libraryPaths.linuxStatic;      // e.g., "libfoo.a"
        assignment->libraryPaths.macosShared     = libraryPaths.macosShared;      // e.g., "libfoo.dylib"
        assignment->libraryPaths.macosStatic     = libraryPaths.macosStatic;      // e.g., "libfoo.a"
        assignment->libraryPaths.genericDynamic  = libraryPaths.genericDynamic;   // fallback .so/.dll/.dylib
        assignment->libraryPaths.genericStatic   = libraryPaths.genericStatic;    // fallback .a/.lib

        assignment->setPosition(startToken, currentToken);
        assignment->setSpan(span);

        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();

        return assignment;
    } else if (currentToken.getType() == TokenTypes::LeftBrace) {
        eat(TokenTypes::LeftBrace);
        std::vector<std::shared_ptr<Statement>> functions;

        while (currentToken.getType() != TokenTypes::RightBrace) {
            if (currentToken.getType() == TokenTypes::Function) {
                eat(TokenTypes::Function);
                std::string functionName = currentToken.getValue();
                eat(TokenTypes::Identifier, [&]() {
                    std::string suggestion = Console::formatString(
                        "To resolve this:\n"
                        "1. Provide a valid function name after 'fn'\n"
                        "2. Check extern function syntax\n"
                        "3. Expected token: identifier, found '%s'",
                        getTokenTypeName(currentToken.getType()).c_str()
                    );
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        expectedIdentifierMessage("function name"),
                        suggestion,
                        errorSpanAtCurrentToken()
                    );
                });
    
                auto function = std::dynamic_pointer_cast<FunctionDeclaration>(
                    parseLambdaFunction(functionName));
                if (!function) {
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        "Failed to parse extern function in block",
                        "To resolve this:\n1. Verify lambda function syntax\n2. Check parameter and return type syntax\n3. Ensure proper function body",
                        span
                    );
                    return nullptr;
                }
                
                function->isExtern = true;
                function->libraryPaths = libraryPaths;
                function->externName = functionName;
                function->setPosition(startToken, currentToken);
                function->setSpan(span);
    
                functions.push_back(function);
                
            } else if (currentToken.getType() == TokenTypes::Let || currentToken.getType() == TokenTypes::Const) {
                auto assignment = std::dynamic_pointer_cast<AssignVariable>(parseAssignment());
                if (!assignment) {
                    console.reportError(
                        Console::SYNTAX_ERROR,
                        "Invalid assignment after let/const in extern block",
                        "To resolve this:\n1. Verify assignment syntax\n2. Check for valid variable declaration\n3. Ensure proper initialization",
                        span
                    );
                    return nullptr;
                }
                assignment->isExtern = true;
                assignment->externName = assignment->getName();
                assignment->libraryPaths.windowsDynamic  = libraryPaths.windowsDynamic;   // e.g., "lib/foo.dll"
                assignment->libraryPaths.windowsStatic   = libraryPaths.windowsStatic;    // e.g., "lib/foo.lib"
                assignment->libraryPaths.linuxShared     = libraryPaths.linuxShared;      // e.g., "libfoo.so"
                assignment->libraryPaths.linuxStatic     = libraryPaths.linuxStatic;      // e.g., "libfoo.a"
                assignment->libraryPaths.macosShared     = libraryPaths.macosShared;      // e.g., "libfoo.dylib"
                assignment->libraryPaths.macosStatic     = libraryPaths.macosStatic;      // e.g., "libfoo.a"
                assignment->libraryPaths.genericDynamic  = libraryPaths.genericDynamic;   // fallback .so/.dll/.dylib
                assignment->libraryPaths.genericStatic   = libraryPaths.genericStatic;    // fallback .a/.lib

                assignment->setPosition(startToken, currentToken);
                assignment->setSpan(span);

                functions.push_back(assignment);
            } else {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    Console::formatString("Expected 'fn', 'let', or 'const' in extern block, found '%s'", 
                        getTokenTypeName(currentToken.getType()).c_str()),
                    "To resolve this:\n1. Use 'fn' for function declarations or 'let'/'const' for variable declarations\n2. Check extern block syntax\n3. Ensure valid declarations",
                    span
                );
                return nullptr;
            }

            if (currentToken.getType() == TokenTypes::Semicolon) {
                eat(TokenTypes::Semicolon);
            }
        }

        eat(TokenTypes::RightBrace, [&]() {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Close extern block with '}'\n"
                "2. Check for matching braces\n"
                "3. Expected token: '}', found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                Console::formatString("Expected '}' to close extern block, found '%s'", 
                    getTokenTypeName(currentToken.getType()).c_str()),
                suggestion,
                span
            );
        });

        span.end.line = previousToken.getLine();
        span.end.col = previousToken.getColumn();
        span.end.filePath = previousToken.getFilePath();

        auto block = std::make_shared<BlockStatement>(functions);
        block->setPosition(startToken, currentToken);
        block->setSpan(span);
        return block;
    }

    console.reportError(
        Console::SYNTAX_ERROR,
        Console::formatString("Expected 'fn', 'let', 'const', or '{' after extern library paths, found '%s'", 
            getTokenTypeName(currentToken.getType()).c_str()),
        "To resolve this:\n1. Use 'fn' for function declarations, 'let'/'const' for variables, or '{' for a block\n2. Check extern declaration syntax\n3. Ensure valid declarations",
        span
    );
    return nullptr;
}

std::shared_ptr<Statement> Parser::parseIntrinsicFunction() {
    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();

    eat(TokenTypes::Intrinsic, [&]() {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Start intrinsic declaration with 'intrinsic' keyword\n"
            "2. Check for correct syntax\n"
            "3. Expected token: 'intrinsic', found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            Console::formatString("Expected 'intrinsic' keyword, found '%s'", 
                getTokenTypeName(currentToken.getType()).c_str()),
            suggestion,
            span
        );
    });

    if (currentToken.getType() == TokenTypes::Function) {
        eat(TokenTypes::Function);
    }

    std::string functionName = currentToken.getValue();
    eat(TokenTypes::Identifier, [&]() {
        std::string suggestion = Console::formatString(
            "To resolve this:\n"
            "1. Provide a valid function name after 'intrinsic'\n"
            "2. Check intrinsic function syntax\n"
            "3. Expected token: identifier, found '%s'",
            getTokenTypeName(currentToken.getType()).c_str()
        );
        console.reportError(
            Console::SYNTAX_ERROR,
            expectedIdentifierMessage("intrinsic function name"),
            suggestion,
            errorSpanAtCurrentToken()
        );
    });

    std::shared_ptr<FunctionDeclaration> function = std::dynamic_pointer_cast<FunctionDeclaration>(
        parseLambdaFunction(functionName));
    if (!function) {
        console.reportError(
            Console::SYNTAX_ERROR,
            "Failed to parse intrinsic function declaration",
            "To resolve this:\n1. Verify lambda function syntax\n2. Check parameter and return type syntax\n3. Ensure proper function body",
            span
        );
        return nullptr;
    }

    function->isIntrinsic = true;
    function->intrinsicName = functionName;
    function->setPosition(startToken, currentToken);
    function->setSpan(span);

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    return function;
}

std::shared_ptr<Statement> Parser::parseFunctionDeclaration(
    parameterType paramTypes,
    std::shared_ptr<Type> type
) {
    return parseFunctionDeclaration("", paramTypes, type);
}

std::shared_ptr<Statement> Parser::parseFunctionDeclaration(
    const std::string& definedName,
    parameterType paramTypes,
    std::shared_ptr<Type> type
) {
    Token startToken = currentToken;
    FileSpan span;
    span.start.line = startToken.getLine();
    span.start.col = startToken.getColumn();
    span.start.filePath = startToken.getFilePath();

    std::string name = definedName;
    
    if (name.empty()) {
        eat(TokenTypes::Function, [&]() {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Start function declaration with 'fn' keyword\n"
                "2. Check for correct syntax\n"
                "3. Expected token: 'fn', found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                Console::formatString("Expected 'fn' keyword, found '%s'", 
                    getTokenTypeName(currentToken.getType()).c_str()),
                suggestion,
                span
            );
        });
        name = currentToken.getValue();
        eat(TokenTypes::Identifier, [&]() {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Provide a valid function name after 'fn'\n"
                "2. Check function declaration syntax\n"
                "3. Expected token: identifier, found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                expectedIdentifierMessage("function name"),
                suggestion,
                errorSpanAtCurrentToken()
            );
        });
    }
    
    DEBUG_LOG("Parsing function " + name);

    parameterType types;
    if (paramTypes.empty()) {
        if (currentToken.getType() == TokenTypes::LessThan) {
            types = parseTypeParametersForDeclaration();

            // Unconstrained <T> is fine — instantiation is deferred to call sites.
            // Keep the error only if the user wrote `extends` and left it empty.
        }
    } else {
        types = paramTypes;
    }
    
    const bool exprLambda = g_lambdaExprForm && g_lambdaExprHint;
    std::shared_ptr<FunctionType> exprHint = exprLambda ? g_lambdaExprHint : nullptr;
    g_lambdaExprForm = false;
    g_lambdaExprHint = nullptr;

    const std::shared_ptr<Type> canAsShortReturn = g_canAsShortReturn;
    g_canAsShortReturn = nullptr;
    std::vector<std::shared_ptr<Statement>> parameters;
    if (!canAsShortReturn) parameters = parseParameters();
    if (g_canAsNoParams) {
        g_canAsNoParams = false;
        if (!parameters.empty()) {
            console.reportError(Console::SYNTAX_ERROR,
                "A 'can as' conversion takes no parameters (the value being converted is `this`)",
                "To resolve this:\n1. Write `can as T () => T { ... }` or the short form `can as T { ... }`\n"
                "2. Read the value through `this`",
                span);
            return nullptr;
        }
    }

    // `constructor(x: int) : Parent(x) { ... }` (class constructors only). The clause becomes the first statement of
    // the body, `this.__base.constructor(x);`, so it goes through the normal method-call path (overloads, conversions).
    bool hasParentInit = false;
    std::string parentInitName;
    std::vector<std::shared_ptr<Statement>> parentInitArgs;
    Token parentInitToken = currentToken;
    {
        const std::string ctorSuffix = ".constructor";
        const bool isCtorName = name.size() > ctorSuffix.size()
            && name.compare(name.size() - ctorSuffix.size(), ctorSuffix.size(), ctorSuffix) == 0;
        if (isCtorName && currentToken.getType() == TokenTypes::Colon) {
            eat(TokenTypes::Colon);
            parentInitToken = currentToken;
            parentInitName = currentToken.getValue();
            eat(TokenTypes::Identifier);
            parentInitArgs = parseArguments(TokenTypes::LeftParen, TokenTypes::RightParen, TokenTypes::Assign);
            hasParentInit = true;
            g_lastParentInitName = parentInitName;
        }
    }

    if (type) {
        auto param = std::make_shared<ParameterStatement>("this", nullptr, true);
        param->setType(Type::createPointerType(type));
        param->setSpan(span);
        parameters.insert(parameters.begin(), std::dynamic_pointer_cast<Statement>(param));
    }

    std::shared_ptr<Type> returnType = nullptr;
    std::vector<std::string> returnDataType;
    std::shared_ptr<BlockStatement> exprBody;
    if (exprLambda && currentToken.getType() == TokenTypes::Arrow) {
        // `(x: int) => x + 1`: the return type comes from the declared target type, the body is `return <expr>;`.
        eat(TokenTypes::Arrow);
        returnType = exprHint->returnType ? exprHint->returnType : resolveType({"void"});
        std::shared_ptr<Statement> value = parseExpression();
        if (!value) {
            console.reportError(Console::SYNTAX_ERROR, "Failed to parse lambda expression body",
                "To resolve this:\n1. Write an expression after '=>'\n2. Or use the block form `(x: int) => int { return ...; }`",
                span);
            return nullptr;
        }
        std::vector<std::shared_ptr<Statement>> stmts;
        stmts.push_back(std::make_shared<ReturnStatement>(value));
        exprBody = std::make_shared<BlockStatement>(stmts);
        g_lambdaExprBuilt = true;
    } else if (currentToken.getType() != TokenTypes::LeftBrace) {
        eat(TokenTypes::Arrow, [&]() {
            std::string suggestion = Console::formatString(
                "To resolve this:\n"
                "1. Use '=>' for return type\n"
                "2. Check function declaration syntax\n"
                "3. Expected token: '=>', found '%s'",
                getTokenTypeName(currentToken.getType()).c_str()
            );
            console.reportError(
                Console::SYNTAX_ERROR,
                Console::formatString("Expected '=>' for return type, found '%s'", 
                    getTokenTypeName(currentToken.getType()).c_str()),
                suggestion,
                span
            );
        });
        returnDataType = parseType();
        returnType = resolveType(returnDataType);
    } else {
        returnType = canAsShortReturn ? canAsShortReturn : resolveType({"void"});
    }

    std::shared_ptr<BlockStatement> body;

    if (exprBody) {
        body = exprBody;
    } else if (currentToken.getType() == TokenTypes::LeftBrace) {
        body = std::dynamic_pointer_cast<BlockStatement>(parseBlock());
        if (!body) {
            console.reportError(
                Console::SYNTAX_ERROR,
                "Failed to parse function body",
                "To resolve this:\n1. Verify block syntax\n2. Check for valid block structure\n3. Ensure block starts with '{'",
                span
            );
            return nullptr;
        }
    } else {
        body = BlockStatement::create();
    }

    if (hasParentInit && body) {
        auto baseAccess = std::make_shared<MemberAccess>("this", "__base");
        baseAccess->setPosition(parentInitToken, previousToken);
        auto initCall = std::make_shared<Call>(std::static_pointer_cast<Statement>(baseAccess), "constructor", parentInitArgs);
        initCall->setPosition(parentInitToken, previousToken);
        body->statements.insert(body->statements.begin(), initCall);
    }

    span.end.line = previousToken.getLine();
    span.end.col = previousToken.getColumn();
    span.end.filePath = previousToken.getFilePath();

    if (!types.empty()) {
        std::vector<std::shared_ptr<Statement>> monomorphizedFunctions;

        // Unconstrained <T>: there is no finite list of types to specialize for, so nothing is
        // emitted eagerly. Return a template declaration; FunctionDeclaration::express registers it
        // with GenericInstantiator (with its declaring scope) and Call::express instantiates it on
        // first use. NOTE: constraints written on the other parameters of the same declaration are
        // not enforced for such a function.
        const bool anyUnconstrained = std::any_of(types.begin(), types.end(),
            [](const auto& tp) { return tp.second.empty(); });
        if (anyUnconstrained) {
            auto tmplDecl = std::make_shared<FunctionDeclaration>(name, parameters, body, returnType);
            tmplDecl->isGenericTemplate = true;
            for (const auto& tp : types) tmplDecl->typeParams.emplace_back(tp.first, std::string());
            tmplDecl->setPosition(startToken, currentToken);
            tmplDecl->setSpan(span);
            return tmplDecl;
        }

        // Special case: Single type parameter with simple alternatives
        if (types.size() == 1 && !types[0].second.empty()) {
            const auto& typeParam = types[0];
            const auto& constraints = typeParam.second;

            bool allSimple = std::all_of(constraints.begin(), constraints.end(),
                [](const std::vector<std::string>& c) {
                    return c.size() == 1 && c[0] != "any" && c[0] != "variant";
                });

            if (allSimple) {
                for (const auto& constraint : constraints) {
                    std::vector<std::pair<std::string, std::vector<std::string>>> selectedTypes = {
                        {typeParam.first, constraint}
                    };

                    std::string specializedName = generateSpecializedNameForDecleration(name, selectedTypes);
                    
                    std::vector<std::shared_ptr<Statement>> clonedParameters;
                    for (const auto& param : parameters) {
                        clonedParameters.push_back(param->clone());
                    }
                    
                    // Substitute the type parameter in the signature, otherwise T stays an unknown user type
                    auto concreteType = resolveType(constraint);
                    auto specReturnType = substituteTypeParam(returnType, typeParam.first, concreteType);
                    for (auto& cp : clonedParameters) {
                        if (auto ps = std::dynamic_pointer_cast<ParameterStatement>(cp)) {
                            ps->setType(substituteTypeParam(ps->getType(), typeParam.first, concreteType));
                        }
                    }

                    auto func = std::make_shared<FunctionDeclaration>(
                        specializedName, clonedParameters, std::dynamic_pointer_cast<BlockStatement>(body->clone()), specReturnType);
                    
                    func->addGenericParam(typeParam.first);
                    func->bindGeneric(typeParam.first, resolveType(constraint));
                    // Rewrite `T` / `name<T>` inside the cloned body (spelling matches the specialized name).
                    GenericInstantiator::substituteInStatement(func->body,
                        {GenericBinding{typeParam.first, concreteType, spellConstraintForName(constraint)}});
                    func->setPosition(startToken, currentToken);
                    func->setSpan(span);
                    
                    monomorphizedFunctions.push_back(func);
                }
                auto block = std::make_shared<BlockStatement>(monomorphizedFunctions);
                block->setPosition(startToken, currentToken);
                block->setSpan(span);
                return block;
            }
        }

        // General case: Use cartesian product for multiple type parameters
        std::vector<size_t> indices(types.size(), 0);
        std::vector<size_t> sizes;
        for (const auto& type : types) {
            sizes.push_back(type.second.empty() ? 1 : type.second.size());
        }

        bool done = false;
        while (!done) {
            std::vector<std::pair<std::string, std::vector<std::string>>> selectedTypes;
            for (size_t i = 0; i < types.size(); ++i) {
                const auto& type = types[i];
                std::vector<std::string> selectedConstraint;
                if (!type.second.empty()) {
                    selectedConstraint = type.second[indices[i]];
                }
                selectedTypes.emplace_back(type.first, selectedConstraint);
            }

            std::string specializedName = generateSpecializedNameForDecleration(name, selectedTypes);

            // Each specialization gets its own parameter copies so they never share state
            std::vector<std::shared_ptr<Statement>> clonedParameters;
            for (const auto& param : parameters) {
                clonedParameters.push_back(param->clone());
            }
            auto specReturnType = returnType;
            for (const auto& selected : selectedTypes) {
                if (selected.second.empty()) continue;
                auto concreteType = resolveType(selected.second);
                specReturnType = substituteTypeParam(specReturnType, selected.first, concreteType);
                for (auto& cp : clonedParameters) {
                    if (auto ps = std::dynamic_pointer_cast<ParameterStatement>(cp)) {
                        ps->setType(substituteTypeParam(ps->getType(), selected.first, concreteType));
                    }
                }
            }
            auto func = std::make_shared<FunctionDeclaration>(
                specializedName, clonedParameters, std::dynamic_pointer_cast<BlockStatement>(body->clone()), specReturnType);

            for (const auto& genericPair : types) {
                func->addGenericParam(genericPair.first);
            }

            std::vector<GenericBinding> bodyBindings;
            for (const auto& selected : selectedTypes) {
                if (!selected.second.empty()) {
                    auto concrete = resolveType(selected.second);
                    func->bindGeneric(selected.first, concrete);
                    bodyBindings.push_back({selected.first, concrete, spellConstraintForName(selected.second)});
                }
            }
            GenericInstantiator::substituteInStatement(func->body, bodyBindings);

            func->setPosition(startToken, currentToken);
            func->setSpan(span);
            monomorphizedFunctions.push_back(func);

            for (size_t i = types.size(); i-- > 0;) {
                indices[i]++;
                if (indices[i] < sizes[i]) {
                    break;
                } else {
                    indices[i] = 0;
                    if (i == 0) done = true;
                }
            }
        }

        auto block = std::make_shared<BlockStatement>(monomorphizedFunctions);
        block->setPosition(startToken, currentToken);
        block->setSpan(span);
        return block;
    }

    // Normal function without generics.
    // returnType is already resolved above; resolving the empty returnDataType again
    // (functions declared without '=>') would report "Empty type specification".
    auto function = std::make_shared<FunctionDeclaration>(name, parameters, body, returnType);
    function->setPosition(startToken, currentToken);
    function->setSpan(span);
    return function;
}

// Same spelling generateSpecializedNameForDecleration uses for one constraint ("*"->"ptr", "["->"arr"),
// so a rewritten callee `sort_T` becomes exactly the specialized declaration name `sort_<spelling>`.
static std::string spellConstraintForName(const std::vector<std::string>& parts) {
    std::string out;
    for (size_t j = 0; j < parts.size(); ++j) {
        const auto& part = parts[j];
        if (part == "*") out += "ptr";
        else if (part == "&") out += "ref";
        else if (part == ".") out += "_";
        else if (part == "[") out += "arr";
        else if (part == "]") {}
        else out += part;
        if (j + 1 < parts.size()) out += "_";
    }
    return out;
}

std::string Parser::generateSpecializedNameForDecleration( 
    const std::string& baseName,
    const std::vector<std::pair<std::string, std::vector<std::string>>>& types
) {
    if (types.empty()) return baseName;

    std::ostringstream oss;
    oss << baseName;

    for (size_t i = 0; i < types.size(); ++i) {
        oss << "_";
        const auto& [genericName, concreteType] = types[i];

        for (size_t j = 0; j < concreteType.size(); ++j) {
            const auto& part = concreteType[j];
            if (part == "*") {
                oss << "ptr";
            } else if (part == "&") {
                oss << "ref";
            } else if (part == ".") {
                oss << "_";
            } else if (part == "[") {
                oss << "arr";
            } else if (part == "]") {
                // skip or treat as end marker
            } else {
                oss << part;
            }

            if (j < concreteType.size() - 1)
                oss << "_";
        }

        if (i < types.size() - 1)
            oss << "__";
    }

    return oss.str();
}

std::shared_ptr<Statement> Parser::parseLambdaFunction(
    const std::string& lambdaName,
    parameterType paramTypes,
    std::shared_ptr<Type> type
) {
    static int anonCounter = 0;
    if (lambdaName.empty()) {
        std::string name = "lambda_" + std::to_string(anonCounter++);
        return parseFunctionDeclaration(name, paramTypes, type);
    }
    return parseFunctionDeclaration(lambdaName, paramTypes, type);
}

} // namespace Omniscript