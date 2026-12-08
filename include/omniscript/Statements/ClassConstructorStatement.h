#pragma once
#include <omniscript/Statements/Statement.h>

namespace Omniscript {

class UserDefinedType;

// Name of the synthetic first field that embeds a class's base class (single inheritance).
// The derived LLVM struct is { Base __base, <own fields...> }, so a Base* and a Derived* are the same address.
inline constexpr const char* kClassBaseField = "__base";

// Step 6c: name of the hidden vtable-pointer field. The class that first introduces a virtual method (its base chain
// has none) gets `__vptr` (a pointer) right after `__base` (or as element 0 when it has no base); classes derived from
// it reach it through `__base`. Like `__base`, it is never initialised positionally in a field literal.
inline constexpr const char* kClassVptrField = "__vptr";

// The registered base class type of `className` (nullptr when it has none, or is not a class).
std::shared_ptr<UserDefinedType> getBaseClassType(SymbolTableType scope, const std::string& className);

// Name of the base class (searching up the chain, not `className` itself) that declares field `field`;
// empty when no base declares it.
std::string findFieldOwnerInBases(SymbolTableType scope, const std::string& className, const std::string& field);

// Step 2: name of the nearest base class (not `className` itself) that declares method `method`
// ("<Base>.<method>" is registered in scope); empty when no base declares it. Defined in MemberAccessStatement.cpp.
std::string findMethodOwnerInBases(SymbolTableType scope, const std::string& className, const std::string& method);

// Step 5: access control. The access level of every member of a class is registered before the method bodies are
// compiled (ConstructClassPrototype::express). `checkClassMemberAccess` reports an error and returns false when the
// code being compiled in `scope` may not touch `member` of `ownerClass` (the class that DECLARES it). A member that
// was never registered (struct members, module functions, `__base`) is always allowed. Defined in PrototypeStatements.cpp.
void registerClassMemberAccess(const std::string& className, const std::string& member, MemberModifiers::AccessModifier access);
bool checkClassMemberAccess(SymbolTableType scope, const std::string& ownerClass, const std::string& member, const FileSpan& span);

// Step 6b: `abstract class X { }`. True when `className` was declared abstract. `checkClassInstantiable` reports
// "Cannot create an instance of abstract class" and returns false for such a class (true for every other name).
// Defined in PrototypeStatements.cpp.
bool isAbstractClass(const std::string& className);
bool checkClassInstantiable(const std::string& className, const FileSpan& span);

// Step 6d: the vtable slot a call `recv.method(<paramCount args>)` must dispatch through when the receiver is typed
// as a pointer/reference to `className`; -1 when the call stays direct (method not virtual, `final`, or the class
// is not polymorphic). Defined in PrototypeStatements.cpp.
int virtualDispatchSlot(SymbolTableType scope, const std::string& className, const std::string& method, size_t paramCount);

using GenericParamList = std::vector<std::pair<std::string, std::vector<std::vector<std::string>>>>;

class ClassMember : public Member, public TypedStatement {
public:
    ClassMember(
        const std::string& memberName,
        std::shared_ptr<Type> memberType,
        std::shared_ptr<Statement> defaultValue,
        const MemberModifiers& memberModifiers
    ) : Member(memberName, defaultValue, memberModifiers) {
        setType(memberType);
    }

    std::shared_ptr<Statement> getDefaultValue() const { return value; }

    std::shared_ptr<Expression> express(SymbolTableType scope) override;

    std::string toString() const override {
        return "ClassMember(" + modifiers.toString() + name + ")";
    }
};

class ConstructClassPrototype : public NamedStatement, public TypedStatement {
public:
    ConstructClassPrototype(const std::string& className, const std::vector<std::string>& parentClasses = {}, const std::vector<std::shared_ptr<ClassMember>>& structBody = {},
                          const GenericParamList& classTypeParams = {}) :
    parentClasses(parentClasses), body(structBody), typeParams(classTypeParams) {
        setName(className);
    }
    
    std::string getName() const override { return name; }
    std::shared_ptr<Statement> evaluate(SymbolTableType scope) override { return nullptr; }
    std::shared_ptr<Expression> express(SymbolTableType scope) override;
    std::string toString() const override { return "Construct Class: " + name; }
    std::string formatError(const std::string& msg) const override {
        return "Error while construting class '" + name + "'.\n" + msg;
    };

    std::vector<std::shared_ptr<ClassMember>> getBody() const { return body; }
    const std::vector<std::string>& getParentClasses() const { return parentClasses; }

    const GenericParamList& getTypeParams() const { return typeParams; }
    bool isGeneric() const { return !typeParams.empty(); }

    // Step 6b: set by the parser for `abstract class X { }`.
    void setAbstract(bool value) { abstractClass = value; }
    bool isAbstract() const { return abstractClass; }
private:
    bool abstractClass = false;
    std::vector<std::string> parentClasses;
    std::vector<std::shared_ptr<ClassMember>> body;
    GenericParamList typeParams;
};

} //namespace Omniscript