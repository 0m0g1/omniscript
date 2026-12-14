// src\Parser\ParseObjects.cpp
#include <set>
#include <algorithm>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Statements/CallableStatement.h>
#include <omniscript/Statements/FunctionStatement.h>
#include <omniscript/Statements/ModuleAndImportStatements.h>
#include <omniscript/Statements/ClassConstructorStatement.h>
#include <omniscript/Statements/StructConstructorStatement.h>

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Frontend/Parser.h>
#include <omniscript/Frontend/Tokens.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Statements/Statement.h>
#include <omniscript/Types/Types.h>
#include <omniscript/Semantic/Symboltable.h>

namespace Omniscript {

std::shared_ptr<Statement> Parser::parseObject() {
    // eat(TokenTypes::LeftBrace);

    // bool isDictionary = true;
    // auto object = std::make_shared<Object>(); // Start with a generic Object

    // while (currentToken.getType() != TokenTypes::RightBrace) {
    //     std::string propertyName;
    //     std::shared_ptr<Statement> propertyValue;

    //     // Accept identifiers, string literals, and numbers as keys
    //     if (currentToken.getType() == TokenTypes::Identifier || 
    //         currentToken.getType() == TokenTypes::StringLiteral || 
    //         currentToken.getType() == TokenTypes::IntegerLiteral) {
            
    //         // Convert numbers to strings for consistent key handling
    //         if (currentToken.getType() == TokenTypes::IntegerLiteral) {
    //             propertyName = std::to_string(std::stoi(currentToken.getValue()));
    //         } else {
    //             propertyName = currentToken.getValue();
    //         }

    //         // If the key is an identifier, it cannot be part of a dictionary
    //         if (currentToken.getType() == TokenTypes::Identifier) {
    //             isDictionary = false;
    //         }
    
    //         eat(currentToken.getType());

    //         // Check for a colon to determine key-value pair
    //         if (currentToken.getType() == TokenTypes::Colon) {
    //             eat(TokenTypes::Colon);
    //             propertyValue = parseExpression(); // Parse the value expression
    //         } else {
    //             // If there's no colon, it behaves like an object property
    //             isDictionary = false;
    //             propertyValue = std::make_shared<GetVariable>(propertyName);
    //         }

    //         // Set the property on the object
    //         // object->setProperty(propertyName, propertyValue);
    //     } else {
    //         eat(TokenTypes::RightBrace, "Invalid property name in object or dictionary.");
    //     }

    //     // Handle commas or terminate on the right brace
    //     if (currentToken.getType() == TokenTypes::Comma) {
    //         eat(TokenTypes::Comma);
    //     } else if (currentToken.getType() != TokenTypes::RightBrace) {
    //         eat(TokenTypes::RightBrace, "Expected ',' or '}' in object or dictionary.");
    //     }
    // }
    
    // eat(TokenTypes::RightBrace);

    // // Convert to Dictionary if all keys are valid for dictionary
    // if (isDictionary) {
    //     auto dictionary = std::make_shared<Dictionary>();
    //     for (const auto& [key, value] : object->properties) {
    //         dictionary->setProperty(key, value);
    //     }
    //     return std::make_shared<ObjectConstructorStatement>(dictionary);
    // } 
    // return std::make_shared<ObjectConstructorStatement>(object);
    return nullptr;
}

extern std::string g_lastParentInitName;   // ParseFunctions.cpp
extern std::shared_ptr<Type> g_canAsShortReturn;   // ParseFunctions.cpp (short form of `can as T { }`)
extern bool g_canAsNoParams;                       // ParseFunctions.cpp (full form: no parameters allowed)
std::map<std::string, InterfaceInfo>& interfaceRegistry() { static std::map<std::string, InterfaceInfo> m; return m; }
std::map<std::string, std::vector<std::string>>& typeInterfaces() { static std::map<std::string, std::vector<std::string>> m; return m; }
// ---- Stage C2a accessors (used by the IR generator and the conformance pass) ----
// `interface B : A`: every interface B extends (direct and indirect), and each interface's method parameters.
static std::map<std::string, std::vector<std::string>>& interfaceParents() { static std::map<std::string, std::vector<std::string>> m; return m; }
static std::map<std::string, std::vector<std::vector<std::shared_ptr<Statement>>>>& interfaceParams() {
    static std::map<std::string, std::vector<std::vector<std::shared_ptr<Statement>>>> m; return m;
}
// Records `type can A, B`. An interface also promises everything it extends; those implied names are added once, and
// naming one of them explicitly as well is fine (naming the same interface twice yourself is still an error).
static std::set<std::string>& impliedPromises() { static std::set<std::string> s; return s; }
static void addPromises(const std::string& type, const std::vector<std::string>& names) {
    auto& list = typeInterfaces()[type];
    for (const auto& n : names) {
        if (!impliedPromises().erase(type + "|" + n)) list.push_back(n);
        for (const auto& up : interfaceParents()[n]) {
            if (std::find(list.begin(), list.end(), up) != list.end()) continue;
            if (std::find(names.begin(), names.end(), up) != names.end()) continue;
            list.push_back(up);
            impliedPromises().insert(type + "|" + up);
        }
    }
}
std::map<std::string, std::string>& interfaceSlotImpl() { static std::map<std::string, std::string> m; return m; }   // "Type|Iface|slot" -> mangled implementation
void resetInterfaceRegistries() {
    interfaceRegistry().clear();
    typeInterfaces().clear();
    interfaceSlotImpl().clear();
    interfaceParents().clear();
    interfaceParams().clear();
    impliedPromises().clear();
}
bool isInterfaceName(const std::string& n) { return interfaceRegistry().count(n) != 0; }
size_t interfaceMethodCount(const std::string& n) {
    auto it = interfaceRegistry().find(n);
    return it == interfaceRegistry().end() ? 0 : it->second.methods.size();
}
bool typePromisesInterface(const std::string& type, const std::string& iface) {
    auto it = typeInterfaces().find(type);
    if (it == typeInterfaces().end()) return false;
    for (const auto& i : it->second) if (i == iface) return true;
    return false;
}
std::string interfaceSlotImplName(const std::string& type, const std::string& iface, size_t slot) {
    auto it = interfaceSlotImpl().find(type + "|" + iface + "|" + std::to_string(slot));
    return it == interfaceSlotImpl().end() ? std::string() : it->second;
}
bool g_anyImplicitConversion = false;              // set when any `can implicit as T` was parsed (CallStatement.cpp checks it)
std::string castHookSuffix(const std::shared_ptr<Type>& target, bool implicitHook);   // ExpressionStatements.cpp

std::shared_ptr<Statement> Parser::parseClass() {
    Token startToken = currentToken;
    eat(TokenTypes::Class);
    std::string className = currentToken.getValue();
    eat(TokenTypes::Identifier);

    parameterType types;
    if (currentToken.getType() == TokenTypes::LessThan) {
        types = parseTypeParametersForDeclaration();
    }

    std::vector<std::string> parentClasses;
    if (currentToken.getType() == TokenTypes::Colon) {
        eat(TokenTypes::Colon);
        while (currentToken.getType() != TokenTypes::LeftBrace &&
               !(currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can")) {
            if (currentToken.getType() == TokenTypes::Comma) eat(TokenTypes::Comma);
            if (currentToken.getType() == TokenTypes::Public || currentToken.getType() == TokenTypes::Private)
                eat(currentToken.getType()); // Ignore for now
            std::string parent = currentToken.getValue();
            eat(TokenTypes::Identifier);
            // `class Child<T> : Parent<T>`: a generic base is spelled like a generic call ("Parent_T"); the
            // instantiator substitutes T and instantiates the base (GenericInstantiator::ensureInstance).
            if (currentToken.getType() == TokenTypes::LessThan) {
                const std::vector<std::string> baseArgs = parseTypeParametersForCall();
                if (baseArgs.empty()) {
                    console.reportError(Console::SYNTAX_ERROR, "Invalid generic type parameters for base class '" + parent + "'",
                        "To resolve this:\n1. Use `class " + className + " : " + parent + "<T> { ... }`", errorSpanAtCurrentToken());
                    return nullptr;
                }
                parent = generateSpecializedNameForCall(parent, baseArgs);
            }
            parentClasses.push_back(parent);
        }
    }

    {   // `class C : Base can A, B {`
        const auto promised = parseCanInterfaceList();
        addPromises(className, promised);
    }

    std::shared_ptr<Type> thisType = Type::createUserDefinedType(className, Kind::Class);
    std::vector<std::shared_ptr<ClassMember>> members;

    eat(TokenTypes::LeftBrace);

    bool hasConstructor = false;
    bool hasDestructor = false;

    while (currentToken.getType() != TokenTypes::RightBrace) {
        // Position of the member's first token (its modifiers included): errors raised later, while the class is
        // built (a field without a type, a field that fails to evaluate), report this span.
        const FileSpan memberSpan = errorSpanAtCurrentToken();
        MemberModifiers modifiers = parseMemberModifiers();
        // `const n: int = 5;` / `public const n: int = 5;` (K15): the modifier parser does not take `const`.
        while (currentToken.getType() == TokenTypes::Const) {
            eat(TokenTypes::Const);
            modifiers.isConst = true;
        }

        // ---- TEXTUAL INCLUDE (class body) ----
        if (currentToken.getType() == TokenTypes::Include) {
            FileSpan incSpan;
            incSpan.start.line = currentToken.getLine();
            incSpan.start.col  = currentToken.getColumn();
            incSpan.start.filePath = currentToken.getFilePath();

            eat(TokenTypes::Include);
            if (currentToken.getType() != TokenTypes::StringLiteral) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Expected string literal after 'include'.",
                    errorSpanAtCurrentToken());
                return nullptr;
            }
            const std::string incPath = currentToken.getValue();
            eat(TokenTypes::StringLiteral);
            if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);

            incSpan.end.line = previousToken.getLine();
            incSpan.end.col  = previousToken.getColumn();
            incSpan.end.filePath = previousToken.getFilePath().empty()
                ? incSpan.start.filePath : previousToken.getFilePath();

            auto incStmt = std::make_shared<IncludeStatement>(incPath);
            incStmt->setSpan(incSpan);

            const std::string src = incStmt->getSourceText();
            if (src.empty()) continue;

            // Wrap in a synthetic class so the included contents are parsed as CLASS
            // MEMBERS (methods -> '<synName>.<method>'), not as a standalone program.
            // `__inc__` prefix makes the name astronomically unlikely to collide with
            // any user-written class. The `{`/`}` are placed flush against the source
            // so line numbers stay identical; only line 1's columns get a small shift.
            const std::string synName = "__inc__" + className;
            const std::string wrapped = "class " + synName + " {" + src + "}";
            Lexer incLexer(wrapped, incPath);
            Parser incParser(incLexer);
            auto parsed = incParser.parse();

            bool spliced = false;
            for (auto& s : parsed) {
                if (auto cp = std::dynamic_pointer_cast<ConstructClassPrototype>(s)) {
                    for (auto& cm : cp->getBody()) {
                        if (!cm) continue;
                        const std::string mName = cm->getName();

                        // parseClass auto-inserts a default ctor (ClassMember name =
                        // class name) and dtor (ClassMember name = "~<classname>")
                        // when none was found in its body. Skip those: the OUTER class
                        // will insert its own defaults if the include contributed none.
                        if (mName == synName || mName == "~" + synName) continue;

                        // A user-written ctor/dtor appears with the literal member
                        // names "constructor" / "destructor". Mark them so the outer
                        // class does not also auto-insert defaults on top of them.
                        if (mName == "constructor") hasConstructor = true;
                        if (mName == "destructor") hasDestructor = true;

                        // Rename the FunctionDeclaration from '<synName>.method' to
                        // '<className>.method'. The ClassMember's own name (e.g.
                        // "init") is already bare and matches what parseClass produces
                        // for inline methods, so it stays untouched.
                        if (auto fn = std::dynamic_pointer_cast<FunctionDeclaration>(cm->getValue())) {
                            const std::string fnName = fn->getName();
                            if (fnName.rfind(synName + ".", 0) == 0) {
                                fn->setName(className + fnName.substr(synName.size()));
                            }
                            fn->pushContext(className);
                        }
                        members.push_back(cm);
                    }
                    spliced = true;
                    break;
                }
            }
            if (!spliced) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Included file '" + incPath + "' could not be parsed as class members.",
                    incSpan);
            }
            continue;
        }
                
        std::string memberName;
        bool isDestructor = false;
        if (currentToken.getType() == TokenTypes::Tilde) {
            eat(currentToken.getType());
            // memberName = "~";
            isDestructor = true;
        }

        if (currentToken.getType() != TokenTypes::Identifier) {
            eat(TokenTypes::Identifier, "Expected identifier in class body.");
            return nullptr;
        }

        memberName += currentToken.getValue();
        eat(TokenTypes::Identifier);

        if (memberName == "constructor") hasConstructor = true;
        if (isDestructor && memberName == "destructor") hasDestructor = true;

        std::shared_ptr<Type> typeExpr = nullptr;
        if (currentToken.getType() == TokenTypes::Colon) {
            eat(TokenTypes::Colon);
            auto parsedType = parseType();
            typeExpr = resolveType(parsedType);
        }

        std::shared_ptr<Statement> valueExpr = nullptr;
        if (currentToken.getType() == TokenTypes::Assign) {
            eat(TokenTypes::Assign);
            valueExpr = parseExpression();
            if (auto ctxAware = std::dynamic_pointer_cast<ContextAwareStatement>(valueExpr)) {
                ctxAware->pushContext(className);
            }
        } else if (currentToken.getType() == TokenTypes::LeftParen &&
                   (memberName == "constructor" || memberName == "destructor") &&
                   lexer.peekToken(1).getType() == TokenTypes::RightParen &&
                   lexer.peekToken(2).getType() == TokenTypes::Assign &&
                   lexer.peekToken(3).getValue() == "default") {
            // `constructor() = default;` / `destructor() = default;` (K14): the compiler-generated one is the
            // empty body (field defaults are applied by the instance creation / constructor entry).
            eat(TokenTypes::LeftParen);
            eat(TokenTypes::RightParen);
            eat(TokenTypes::Assign);
            eat(currentToken.getType());   // `default`
            auto emptyBody = BlockStatement::create();
            auto defaulted = std::make_shared<FunctionDeclaration>(
                className + "." + memberName,
                std::vector<std::shared_ptr<Statement>>{},
                emptyBody,
                resolveType({"void"})
            );
            defaulted->pushContext(className);
            valueExpr = defaulted;
            modifiers.isDefault = true;
        } else if (currentToken.getType() == TokenTypes::LeftParen && modifiers.isAbstract) {
            // 6a: `abstract area(a: int) => int;` - a pure virtual method has no body. It is built like the
            // defaulted ctor above (empty body, no `this` parameter: that is added when the class is expressed).
            // Semantic checks (must be in a class that can be derived from, override required in D) are step 6b.
            auto params = parseParameters();
            std::shared_ptr<Type> retType = resolveType({"void"});
            if (currentToken.getType() == TokenTypes::Arrow || currentToken.getType() == TokenTypes::Lambda) {
                eat(currentToken.getType());
                retType = resolveType(parseType());
            }
            if (currentToken.getType() != TokenTypes::Semicolon) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Abstract method '" + memberName + "' of class '" + className + "' cannot have a body; end it with ';'.",
                    errorSpanAtCurrentToken());
                return nullptr;
            }
            auto abstractFn = std::make_shared<FunctionDeclaration>(
                className + "." + memberName,
                params,
                BlockStatement::create(),
                retType
            );
            abstractFn->pushContext(className);
            valueExpr = abstractFn;
        } else if (currentToken.getType() == TokenTypes::LeftParen) {
            g_lastParentInitName.clear();
            valueExpr = parseLambdaFunction(className + "." + memberName);
            if (!g_lastParentInitName.empty()) {
                const std::string initName = g_lastParentInitName;
                g_lastParentInitName.clear();
                if (parentClasses.empty()) {
                    console.reportError(Console::SYNTAX_ERROR,
                        "Class '" + className + "' has no base class, so its constructor cannot call '" + initName + "(...)'.",
                        errorSpanAtCurrentToken());
                } else if (std::find(parentClasses.begin(), parentClasses.end(), initName) == parentClasses.end()) {
                    console.reportError(Console::SYNTAX_ERROR,
                        "'" + initName + "' is not a base class of '" + className + "' (its base is '" + parentClasses.front() + "').",
                        errorSpanAtCurrentToken());
                }
            }
            auto methodExpr = std::dynamic_pointer_cast<FunctionDeclaration>(valueExpr);
            if (!methodExpr) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Could not parse method '" + memberName + "' of class '" + className + "'.",
                    FileSpan{});
                return nullptr;
            }
            methodExpr->pushContext(className);
        }

        auto member = std::make_shared<ClassMember>(memberName, typeExpr, valueExpr, modifiers);
        member->setSpan(memberSpan);
        members.push_back(member);

        if (currentToken.getType() == TokenTypes::Semicolon) {
            eat(TokenTypes::Semicolon);
        }
    }

    eat(TokenTypes::RightBrace);
    
    if (!hasConstructor) {
        MemberModifiers modifiers;
        auto emptyBody = BlockStatement::create();
        auto defaultCtor = std::make_shared<FunctionDeclaration>(
            className + ".constructor",
            std::vector<std::shared_ptr<Statement>>{},
            emptyBody,
            resolveType({"void"})
        );
        auto ctorMember = std::make_shared<ClassMember>(
            className,
            resolveType({"void"}),
            defaultCtor,
            modifiers
        );
        members.insert(members.begin(), ctorMember);
    }
    
    if (!hasDestructor) {
        MemberModifiers modifiers;
        auto emptyBody = BlockStatement::create();
        auto defaultDtor = std::make_shared<FunctionDeclaration>(
            className + ".destructor",
            std::vector<std::shared_ptr<Statement>>{},
            emptyBody,
            resolveType({"void"})
        );
        auto dtorMember = std::make_shared<ClassMember>(
            "~" + className,
            resolveType({"void"}),
            defaultDtor,
            modifiers
        );
        members.push_back(dtorMember);
    }    

    auto classStatement = std::make_shared<ConstructClassPrototype>(className, parentClasses, members, types);
    classStatement->setPosition(startToken, currentToken);
    return classStatement;
}

// ---- operator overloading helpers (shared by the in-struct and the out-of-struct form) ----

// `canIdx` = lookahead index of `can`. Recognises the operator spelled right after it and requires `(` after that.
bool Parser::matchOperatorAfterCan(int canIdx, std::string& opName, int& opTokens) {
    opName.clear();
    opTokens = 0;
    const int b = canIdx;
    switch (lexer.peekToken(b + 1).getType()) {
        case TokenTypes::Plus:         opName = "+";   opTokens = 1; break;
        case TokenTypes::Minus:        opName = "-";   opTokens = 1; break;
        case TokenTypes::Multiply:     opName = "*";   opTokens = 1; break;
        case TokenTypes::Divide:       opName = "/";   opTokens = 1; break;
        case TokenTypes::Modulo:       opName = "%";   opTokens = 1; break;
        case TokenTypes::Equals:       opName = "==";  opTokens = 1; break;
        case TokenTypes::NotEquals:    opName = "!=";  opTokens = 1; break;
        case TokenTypes::LessThan:     opName = "<";   opTokens = 1; break;
        case TokenTypes::GreaterThan:  opName = ">";   opTokens = 1; break;
        case TokenTypes::LessEqual:    opName = "<=";  opTokens = 1; break;
        case TokenTypes::GreaterEqual: opName = ">=";  opTokens = 1; break;
        case TokenTypes::BitwiseAnd:   opName = "&";   opTokens = 1; break;
        case TokenTypes::BitwiseOr:    opName = "|";   opTokens = 1; break;
        case TokenTypes::BitwiseXor:   opName = "^";   opTokens = 1; break;
        case TokenTypes::ShiftLeft:    opName = "<<";  opTokens = 1; break;
        case TokenTypes::ShiftRight:   opName = ">>";  opTokens = 1; break;
        case TokenTypes::LogicalNot:   opName = "!";   opTokens = 1; break;
        case TokenTypes::Tilde:        opName = "~";   opTokens = 1; break;
        case TokenTypes::Increment:    opName = "++";  opTokens = 1; break;
        case TokenTypes::Decrement:    opName = "--";  opTokens = 1; break;
        case TokenTypes::PlusAssign:     opName = "+="; opTokens = 1; break;
        case TokenTypes::MinusAssign:    opName = "-="; opTokens = 1; break;
        case TokenTypes::MultiplyAssign: opName = "*="; opTokens = 1; break;
        case TokenTypes::DivideAssign:   opName = "/="; opTokens = 1; break;
        case TokenTypes::ModuloAssign:   opName = "%="; opTokens = 1; break;
        case TokenTypes::LeftBracket:
            if (lexer.peekToken(b + 2).getType() == TokenTypes::RightBracket) {
                if (lexer.peekToken(b + 3).getType() == TokenTypes::Assign) { opName = "[]="; opTokens = 3; }
                else { opName = "[]"; opTokens = 2; }
            }
            break;
        default: break;
    }
    if (opTokens == 0 || lexer.peekToken(b + opTokens + 1).getType() != TokenTypes::LeftParen) {
        opName.clear();
        opTokens = 0;
        return false;
    }
    // `can - () => T` (no parameters) is the UNARY minus/plus; `can - (o: T) => R` is the binary one.
    if ((opName == "-" || opName == "+") && lexer.peekToken(b + opTokens + 2).getType() == TokenTypes::RightParen) {
        opName = "unary" + opName;
    }
    return true;
}

// Statement-level lookahead (current token is an identifier): `A can op (`, `A.B can op (`, `A<T, U> can op (`.
bool Parser::isOutOfStructOperatorAhead() {
    int k = 1;
    while (lexer.peekToken(k).getValue() == ".") {
        if (lexer.peekToken(k + 1).getType() != TokenTypes::Identifier) return false;
        k += 2;
    }
    if (lexer.peekToken(k).getType() == TokenTypes::LessThan) {
        int depth = 0;
        const int limit = k + 64;
        for (; k < limit; ++k) {
            const TokenTypes t = lexer.peekToken(k).getType();
            if (t == TokenTypes::LessThan) ++depth;
            else if (t == TokenTypes::GreaterThan) --depth;
            else if (t == TokenTypes::ShiftRight) depth -= 2;
            else if (t == TokenTypes::EOI || t == TokenTypes::Semicolon || t == TokenTypes::LeftBrace ||
                     t == TokenTypes::LeftParen || t == TokenTypes::Assign) return false;
            if (depth <= 0) { ++k; break; }
        }
        if (depth != 0) return false;
    }
    const Token canTok = lexer.peekToken(k);
    if (canTok.getType() != TokenTypes::Identifier || canTok.getValue() != "can") return false;
    if (lexer.peekToken(k + 1).getType() == TokenTypes::As) return true;     // `T can as U ...`
    if (lexer.peekToken(k + 1).getType() == TokenTypes::Identifier && lexer.peekToken(k + 1).getValue() == "implicit" &&
        lexer.peekToken(k + 2).getType() == TokenTypes::As) return true;       // `T can implicit as U ...`
    std::string opName;
    int opTokens = 0;
    return matchOperatorAfterCan(k, opName, opTokens);
}

// Out-of-struct operator:
//     Num can * (o: Num*) => Num { ... }          non-generic: a free function "Num.operator*" with an explicit `this: Num*`
//     DynArray<T> can + (o: DynArray<T>*) => ... generic: handed to the template as an extra member
// For the generic form the method is wrapped in a ConstructStructPrototype of the same name and type parameters;
// GenericInstantiator::registerTemplate recognises that shape and appends the method to the existing template.
std::shared_ptr<Statement> Parser::parseOutOfStructOperator() {
    const Token startToken = currentToken;

    std::string typeName = currentToken.getValue();
    std::vector<std::string> typeTokens{typeName};
    eat(TokenTypes::Identifier);
    while (currentToken.getValue() == ".") {
        eat(currentToken.getType());
        typeName += "." + currentToken.getValue();
        typeTokens.push_back(".");
        typeTokens.push_back(currentToken.getValue());
        eat(TokenTypes::Identifier);
    }

    parameterType typeParams;
    if (currentToken.getType() == TokenTypes::LessThan) {
        typeParams = parseTypeParametersForDeclaration();
        if (typeParams.empty()) return nullptr;      // already reported
    }

    std::string opName;
    int opTokens = 0;
    const bool isImplicitCanAs = currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can" &&
                                 lexer.peekToken(1).getType() == TokenTypes::Identifier &&
                                 lexer.peekToken(1).getValue() == "implicit" && lexer.peekToken(2).getType() == TokenTypes::As;
    const bool isCanAs = isImplicitCanAs || (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can" &&
                         lexer.peekToken(1).getType() == TokenTypes::As);
    if (!isCanAs && (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "can" ||
        !matchOperatorAfterCan(0, opName, opTokens))) {
        console.reportError(Console::SYNTAX_ERROR,
            "Expected 'can <operator> (' or 'can as <type>' after type '" + typeName + "'.",
            errorSpanAtCurrentToken());
        return nullptr;
    }
    eat(TokenTypes::Identifier);                       // `can`
    std::string methodName;
    if (isCanAs) {
        if (isImplicitCanAs) eat(TokenTypes::Identifier);          // `implicit`
        eat(TokenTypes::As);
        std::shared_ptr<Type> target = resolveType(parseType());
        if (!target) {
            console.reportError(Console::SYNTAX_ERROR, "Expected a type after 'can as'.", errorSpanAtCurrentToken());
            return nullptr;
        }
        methodName = typeName + ".operator" + castHookSuffix(target, isImplicitCanAs);
        // Short form `can as T { ... }`: no parameter list and no `=>`; the return type is T.
        if (currentToken.getType() == TokenTypes::LeftBrace) g_canAsShortReturn = target;
        else if (currentToken.getType() == TokenTypes::LeftParen) g_canAsNoParams = true;
        if (isImplicitCanAs) g_anyImplicitConversion = true;
    } else {
        for (int i = 0; i < opTokens; ++i) eat(currentToken.getType());
        methodName = typeName + ".operator" + opName;
    }

    if (!typeParams.empty()) {
        // Plain method: `this` is added when the instantiated struct is expressed, T is substituted per instance.
        auto func = parseLambdaFunction(methodName);
        if (!func) return nullptr;
        std::vector<std::shared_ptr<Statement>> members{func};
        auto proto = std::make_shared<ConstructStructPrototype>(typeName, members, typeParams);
        proto->setPosition(startToken, previousToken);
        return proto;
    }

    std::shared_ptr<Type> thisType = resolveType(typeTokens);
    if (!thisType) thisType = Type::createUserDefinedType(typeName, Kind::Struct);
    // parseFunctionDeclaration inserts `this: T*` as the first parameter when it is given the type.
    auto func = parseLambdaFunction(methodName, {}, thisType);
    if (func) func->setPosition(startToken, previousToken);
    return func;
}

// ---- interfaces (Stage C1) ----
bool Parser::isInterfaceAhead() {
    return currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "interface" &&
           lexer.peekToken(1).getType() == TokenTypes::Identifier &&
           (lexer.peekToken(2).getType() == TokenTypes::LeftBrace || lexer.peekToken(2).getType() == TokenTypes::Colon);
}

// interface Shape { area() => f64; scale(f: f64) => void; }
// v1: signatures only. Records the signatures in interfaceRegistry(); emits nothing.
std::shared_ptr<Statement> Parser::parseInterface() {
    eat(TokenTypes::Identifier);                       // `interface`
    InterfaceInfo info;
    std::vector<std::vector<std::shared_ptr<Statement>>> methodParams;   // C2a: parameters per method, for the dispatch thunks
    info.name = currentToken.getValue();
    eat(TokenTypes::Identifier);

    // `interface B : A, C`: B starts with the methods of its parents (in order), so a type that `can B` implements them too.
    std::vector<std::string> parents;
    if (currentToken.getType() == TokenTypes::Colon) {
        eat(TokenTypes::Colon);
        while (true) {
            std::string parent = currentToken.getValue();
            eat(TokenTypes::Identifier, "Expected an interface name after ':'.");
            while (currentToken.getValue() == ".") {
                eat(currentToken.getType());
                parent += "." + currentToken.getValue();
                eat(TokenTypes::Identifier);
            }
            auto found = interfaceRegistry().find(parent);
            if (found == interfaceRegistry().end()) {
                console.reportError(Console::SYNTAX_ERROR, "Interface '" + info.name + "' extends unknown interface '" + parent + "'.",
                    "To resolve this:\n1. Declare '" + parent + "' before '" + info.name + "'", errorSpanAtCurrentToken());
                return nullptr;
            }
            const auto inherited = interfaceParams()[parent];
            for (size_t i = 0; i < found->second.methods.size() && i < inherited.size(); ++i) {
                bool have = false;
                for (const auto& m : info.methods) have = have || m.name == found->second.methods[i].name;
                if (have) continue;
                info.methods.push_back(found->second.methods[i]);
                methodParams.push_back(inherited[i]);
            }
            for (const auto& up : interfaceParents()[parent]) parents.push_back(up);
            parents.push_back(parent);
            if (currentToken.getType() != TokenTypes::Comma) break;
            eat(TokenTypes::Comma);
        }
    }

    eat(TokenTypes::LeftBrace);
    while (currentToken.getType() != TokenTypes::RightBrace && currentToken.getType() != TokenTypes::EOI) {
        if (currentToken.getType() != TokenTypes::Identifier) {
            console.reportError(Console::SYNTAX_ERROR, "Expected a method signature in interface '" + info.name + "'.",
                "To resolve this:\n1. Write `name(params) => type;`", errorSpanAtCurrentToken());
            return nullptr;
        }
        InterfaceMethodSig sig;
        sig.name = currentToken.getValue();
        eat(TokenTypes::Identifier);
        if (currentToken.getType() != TokenTypes::LeftParen) {
            console.reportError(Console::SYNTAX_ERROR, "Expected '(' after interface method '" + sig.name + "'.", errorSpanAtCurrentToken());
            return nullptr;
        }
        std::vector<std::shared_ptr<Statement>> thisMethodParams;
        for (const auto& p : parseParameters()) {
            if (auto ps = std::dynamic_pointer_cast<ParameterStatement>(p)) sig.paramTypes.push_back(ps->getType());
            thisMethodParams.push_back(p);
        }
        methodParams.push_back(thisMethodParams);
        sig.returnType = resolveType({"void"});
        if (currentToken.getType() == TokenTypes::Arrow || currentToken.getType() == TokenTypes::Lambda) {
            eat(currentToken.getType());
            sig.returnType = resolveType(parseType());
        }
        if (currentToken.getType() == TokenTypes::LeftBrace) {
            console.reportError(Console::SYNTAX_ERROR, "Interface members are signatures only: '" + sig.name + "' cannot have a body.",
                "To resolve this:\n1. End the signature with `;`\n2. Write the body in the type that implements the interface", errorSpanAtCurrentToken());
            return nullptr;
        }
        if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);
        info.methods.push_back(sig);
    }
    eat(TokenTypes::RightBrace);
    auto& reg = interfaceRegistry();
    if (reg.count(info.name)) {
        console.reportError(Console::SYNTAX_ERROR, "Interface '" + info.name + "' is already declared.", errorSpanAtCurrentToken());
        return nullptr;
    }
    reg[info.name] = info;
    interfaceParents()[info.name] = parents;
    interfaceParams()[info.name] = methodParams;

    // C2a: one dispatch thunk per method, `intrinsic fn Shape.area(this: Shape*, ...) => R`. The body is built in IR
    // (defineAtomicIntrinsic, "iface_dispatch:<slot>"): load the slot of the method table and call it with the object.
    const FileSpan thunkSpan = errorSpanAtCurrentToken();
    std::vector<std::shared_ptr<Statement>> thunks;
    for (size_t slot = 0; slot < info.methods.size() && slot < methodParams.size(); ++slot) {
        std::vector<std::shared_ptr<Statement>> ps;
        auto self = std::make_shared<ParameterStatement>("this");
        self->setType(Type::createPointerType(resolveType({info.name})));
        self->setSpan(thunkSpan);
        ps.push_back(self);
        for (const auto& q : methodParams[slot]) ps.push_back(q->clone());
        auto decl = std::make_shared<FunctionDeclaration>(info.name + "." + info.methods[slot].name, ps,
                                                          BlockStatement::create(), info.methods[slot].returnType);
        decl->isIntrinsic = true;
        decl->intrinsicName = "iface_dispatch:" + std::to_string(slot);
        decl->setSpan(thunkSpan);
        thunks.push_back(decl);
    }
    if (thunks.empty()) return BlockStatement::create();
    return std::make_shared<BlockStatement>(thunks);
}

// Statement-level lookahead at an identifier: `A can I`, `A.B can I, J` (not `can as`, `can implicit as`, `can <op>`).
bool Parser::isCanInterfaceAhead() {
    int k = 1;
    while (lexer.peekToken(k).getValue() == ".") {
        if (lexer.peekToken(k + 1).getType() != TokenTypes::Identifier) return false;
        k += 2;
    }
    const Token canTok = lexer.peekToken(k);
    if (canTok.getType() != TokenTypes::Identifier || canTok.getValue() != "can") return false;
    const Token next = lexer.peekToken(k + 1);
    return next.getType() == TokenTypes::Identifier && next.getValue() != "implicit";
}

// `can A, B` (current token = `can`). Interface names may be module-qualified (`M.Shape`).
std::vector<std::string> Parser::parseCanInterfaceList() {
    std::vector<std::string> names;
    if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "can") return names;
    eat(TokenTypes::Identifier);
    while (true) {
        if (currentToken.getType() != TokenTypes::Identifier) {
            console.reportError(Console::SYNTAX_ERROR, "Expected an interface name after 'can'.", errorSpanAtCurrentToken());
            return names;
        }
        std::string n = currentToken.getValue();
        eat(TokenTypes::Identifier);
        while (currentToken.getValue() == "." && lexer.peekToken(1).getType() == TokenTypes::Identifier) {
            eat(currentToken.getType());
            n += "." + currentToken.getValue();
            eat(TokenTypes::Identifier);
        }
        names.push_back(n);
        if (currentToken.getType() == TokenTypes::Comma) { eat(TokenTypes::Comma); continue; }
        break;
    }
    return names;
}

// `Circle can Shape, Printable` after the type (the caller handles the terminating `;`).
std::shared_ptr<Statement> Parser::parseCanInterface() {
    std::string typeName = currentToken.getValue();
    eat(TokenTypes::Identifier);
    while (currentToken.getValue() == ".") {
        eat(currentToken.getType());
        typeName += "." + currentToken.getValue();
        eat(TokenTypes::Identifier);
    }
    const auto promised = parseCanInterfaceList();
    if (promised.empty()) return nullptr;
    addPromises(typeName, promised);
    return BlockStatement::create();
}

std::shared_ptr<Statement> Parser::parseStruct() {
    Token startToken = currentToken;
    eat(TokenTypes::Struct);
    std::string structName = currentToken.getValue();
    eat(TokenTypes::Identifier);

    parameterType typeParams;
    if (currentToken.getType() == TokenTypes::LessThan) {
        typeParams = parseTypeParametersForDeclaration();
    }

    {   // `struct S can A, B {`
        const auto promised = parseCanInterfaceList();
        addPromises(structName, promised);
    }

    std::shared_ptr<Type> thisType = Type::createUserDefinedType(structName, Kind::Struct);
    std::vector<std::shared_ptr<Statement>> body;

    eat(TokenTypes::LeftBrace);

    // After a bad member, skip to the end of that member (its ';', or the struct's '}') so one
    // mistake does not turn the rest of the body into a pile of top-level parse errors. The
    // struct is still returned: the error is already reported and the program will not run.
    auto skipBadMember = [&]() {
        int depth = 0;
        while (currentToken.getType() != TokenTypes::EOI) {
            const TokenTypes t = currentToken.getType();
            if (depth == 0 && t == TokenTypes::Semicolon) { eat(TokenTypes::Semicolon); return; }
            if (depth == 0 && t == TokenTypes::RightBrace) return;
            if (t == TokenTypes::LeftBrace) ++depth;
            else if (t == TokenTypes::RightBrace) --depth;
            eat(t);
        }
    };

    while (currentToken.getType() != TokenTypes::RightBrace &&
           currentToken.getType() != TokenTypes::EOI) {

        // ---- TEXTUAL INCLUDE (struct body) ----
        if (currentToken.getType() == TokenTypes::Include) {
            FileSpan incSpan;
            incSpan.start.line = currentToken.getLine();
            incSpan.start.col  = currentToken.getColumn();
            incSpan.start.filePath = currentToken.getFilePath();

            eat(TokenTypes::Include);
            if (currentToken.getType() != TokenTypes::StringLiteral) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Expected string literal after 'include'.",
                    errorSpanAtCurrentToken());
                skipBadMember();
                continue;
            }
            const std::string incPath = currentToken.getValue();
            eat(TokenTypes::StringLiteral);
            if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);

            incSpan.end.line = previousToken.getLine();
            incSpan.end.col  = previousToken.getColumn();
            incSpan.end.filePath = previousToken.getFilePath();

            auto incStmt = std::make_shared<IncludeStatement>(incPath);
            incStmt->setSpan(incSpan);

            const std::string src = incStmt->getSourceText();
            if (src.empty()) continue;

            // Parse the file's contents in STRUCT context by wrapping in a synthetic
            // struct of the SAME name. Methods come out named '<structName>.<method>'
            // (exactly what parseLambdaFunction(structName + "." + name) would have
            // produced inline). Spans point at incPath because the Lexer is told so.
            const std::string wrapped = "struct " + structName + " {\n" + src + "\n}\n";
            Lexer incLexer(wrapped, incPath);
            Parser incParser(incLexer);
            auto parsed = incParser.parse();

            bool spliced = false;
            for (auto& s : parsed) {
                if (auto cs = std::dynamic_pointer_cast<ConstructStructPrototype>(s)) {
                    for (auto& m : cs->getBody()) {
                        body.push_back(m);   // already named '<structName>.<method>'
                    }
                    spliced = true;
                    break;
                }
            }
            if (!spliced) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Included file '" + incPath + "' could not be parsed as struct members.",
                    incSpan);
            }
            continue;
        }

        // ---- DESTRUCTOR: `~destructor() { ... }` ----
        // Parsed like any other method; it is registered as '<structName>.destructor' (the same
        // name parseClass gives class destructors) and gets the implicit `this` in
        // ConstructStructPrototype::express.
        if (currentToken.getType() == TokenTypes::Tilde) {
            eat(TokenTypes::Tilde);
            if (currentToken.getType() != TokenTypes::Identifier || currentToken.getValue() != "destructor") {
                console.reportError(Console::SYNTAX_ERROR,
                    "Expected 'destructor' after '~' in struct '" + structName + "' (write `~destructor() { ... }`).",
                    errorSpanAtCurrentToken());
                skipBadMember();
                continue;
            }
            eat(TokenTypes::Identifier);
            if (currentToken.getType() != TokenTypes::LeftParen) {
                console.reportError(Console::SYNTAX_ERROR,
                    "Expected '(' after '~destructor' in struct '" + structName + "'.",
                    errorSpanAtCurrentToken());
                skipBadMember();
                continue;
            }
            auto dtor = parseLambdaFunction(structName + ".destructor");
            if (!dtor) {
                skipBadMember(); // the lambda parser already reported the error
                continue;
            }
            body.push_back(dtor);
            if (currentToken.getType() == TokenTypes::Semicolon) {
                eat(TokenTypes::Semicolon);
            }
            continue;
        }

        // ---- CONVERSION HOOK: `can as T { body }` or `can as T () => T { body }` ----
        const bool inStructImplicit = currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can" &&
                                      lexer.peekToken(1).getType() == TokenTypes::Identifier &&
                                      lexer.peekToken(1).getValue() == "implicit" && lexer.peekToken(2).getType() == TokenTypes::As;
        if (inStructImplicit || (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can" &&
            lexer.peekToken(1).getType() == TokenTypes::As)) {
            eat(TokenTypes::Identifier);                       // `can`
            if (inStructImplicit) eat(TokenTypes::Identifier); // `implicit`
            eat(TokenTypes::As);
            std::shared_ptr<Type> target = resolveType(parseType());
            if (!target) {
                console.reportError(Console::SYNTAX_ERROR, "Expected a type after 'can as'.", errorSpanAtCurrentToken());
                skipBadMember();
                continue;
            }
            if (currentToken.getType() == TokenTypes::LeftBrace) g_canAsShortReturn = target;
            else if (currentToken.getType() == TokenTypes::LeftParen) g_canAsNoParams = true;
            if (inStructImplicit) g_anyImplicitConversion = true;
            auto func = parseLambdaFunction(structName + ".operator" + castHookSuffix(target, inStructImplicit));
            g_canAsShortReturn = nullptr;
            g_canAsNoParams = false;
            if (!func) { skipBadMember(); continue; }
            body.push_back(func);
            if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);
            continue;
        }

        // ---- OPERATOR METHOD: `can <op> (params) => ret { body }` ----
        // `can` is a contextual keyword: it only starts an operator when an operator token and then `(` follow.
        // The method is an ordinary method with the reserved name '<struct>.operator<op>', e.g. 'Vec.operator+',
        // 'Vec.operator[]', 'Vec.operator[]='. Unary vs binary is decided later by the parameter count.
        if (currentToken.getType() == TokenTypes::Identifier && currentToken.getValue() == "can") {
            std::string opName;
            int opTokens = 0;
            if (matchOperatorAfterCan(0, opName, opTokens)) {
                eat(TokenTypes::Identifier);                       // `can`
                for (int i = 0; i < opTokens; ++i) eat(currentToken.getType());
                auto func = parseLambdaFunction(structName + ".operator" + opName);
                if (!func) { skipBadMember(); continue; }
                body.push_back(func);
                if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);
                continue;
            }
        }

        if (currentToken.getType() == TokenTypes::Identifier) {
            const Token fieldTok = currentToken;   // for the field's source span
            std::string fieldName = currentToken.getValue();
            eat(TokenTypes::Identifier);

            // `name(` is a method. Deciding this from the token right after the name (as
            // parseClass does) avoids checkIfLambdaExpression(), which misreads parameter
            // lists containing pointer types such as `char*` or `void**`.
            // `name<T>(` is a generic method: `symbolAs<F>(name: char*) => F { ... }`. The type
            // parameters are parsed first and handed to the lambda parser, exactly as for a generic
            // free function (see the `<`/`(` case in Parser::factor).
            parameterType methodTypeParams;
            bool genericMethod = false;
            if (currentToken.getType() == TokenTypes::LessThan) {
                int i = 0;
                if (tryParseTypeParametersLookahead(i) && lexer.peekToken(i).getType() == TokenTypes::LeftParen) {
                    methodTypeParams = parseTypeParametersForDeclaration();
                    genericMethod = true;
                }
            }

            if (currentToken.getType() == TokenTypes::LeftParen) {
                auto func = genericMethod
                    ? parseLambdaFunction(structName + "." + fieldName, methodTypeParams)
                    : parseLambdaFunction(structName + "." + fieldName);
                if (!func) {
                    skipBadMember(); // the lambda parser already reported the error
                    continue;
                }
                body.push_back(func);

                if (currentToken.getType() == TokenTypes::Semicolon) {
                    eat(TokenTypes::Semicolon);
                }
                continue;
            }

            std::vector<std::string> type;
            std::shared_ptr<Statement> value = nullptr;

            if (currentToken.getType() == TokenTypes::Colon) {
                eat(TokenTypes::Colon);
                type = parseType();
            }

            if (currentToken.getType() == TokenTypes::Assign) {
                eat(TokenTypes::Assign);
                value = parseExpression();
            }

            auto field = std::make_shared<ParameterStatement>(fieldName, value);
            field->setSpan(FileSpan(fieldTok.getLine(), fieldTok.getColumn(), fieldTok.getLine(),
                                    fieldTok.getColumn() + static_cast<int>(std::max<size_t>(1, fieldName.size())),
                                    fieldTok.getFilePath()));

            if (!type.empty()) {
                field->setType(resolveType(type));
            } else if (!value) {
                console.reportError(
                    Console::SYNTAX_ERROR,
                    "Field '" + fieldName + "' in struct '" + structName +
                    "' needs a type (': Type') or an initial value.",
                    errorSpanAtCurrentToken());
                skipBadMember();
                continue;
            } else if (auto typed = std::dynamic_pointer_cast<TypedStatement>(value)) {
                if (typed->getType()) {
                    field->setType(typed->getType());
                }
            }
            // An initializer that is not a typed statement leaves the field type unset
            // here so a later stage can infer it, instead of dereferencing null.

            body.push_back(field);
            if (currentToken.getType() == TokenTypes::Semicolon) eat(TokenTypes::Semicolon);

        } else {
            // A reserved word used as a field name gets the "rename it" explanation.
            const std::string msg = Token::isKeywordType(currentToken.getType())
                ? expectedIdentifierMessage("field name")
                : "Unexpected token '" + currentToken.getValue() + "' in struct '" + structName + "' body.";
            console.reportError(Console::SYNTAX_ERROR, msg, errorSpanAtCurrentToken());
            skipBadMember();
        }

    }

    eat(TokenTypes::RightBrace);

    auto structStatement = std::make_shared<ConstructStructPrototype>(structName, body, typeParams);
    structStatement->setPosition(startToken, currentToken);
    structStatement->setSpan(FileSpan(startToken.getLine(), startToken.getColumn(), startToken.getLine(),
                                      startToken.getColumn() + 6, startToken.getFilePath()));   // the `struct` keyword
    return structStatement;
}

}