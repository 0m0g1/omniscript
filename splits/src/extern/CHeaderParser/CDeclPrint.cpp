#include "CHeaderParserInternal.h"

namespace Omniscript {

namespace extern_support {

// =============================================================================
// CType::toString
// =============================================================================
std::string CType::toString() const {
    std::string s;
    for (const auto& q : qualifiers) { s += q; s += ' '; }
    s += base;
    for (int i = 0; i < pointers; ++i) s += '*';
    if (isConstPtr) s += " const";
    if (isRef)      s += '&';
    if (isRvalRef)  s += "&&";
    if (isArray)    { s += '['; s += arraySize; s += ']'; }
    return s;
}

// =============================================================================
// qualifiedName
// =============================================================================
std::string CFunctionDecl::qualifiedName() const {
    std::string q;
    if (!ns.empty())        { q += ns; q += "::"; }
    if (!classOwner.empty()){ q += classOwner; q += "::"; }
    q += name;
    return q;
}

void CFunctionDecl::print(std::ostream& os, int indent) const {
    os << ind(indent);
    if (isTemplate)    os << "[template] ";
    if (isVirtual)     os << "virtual ";
    if (isStatic)      os << "static ";
    if (isInline)      os << "inline ";
    if (isConstexpr)   os << "constexpr ";
    if (isConstructor) os << "[ctor] ";
    else if (isDestructor) os << "[dtor] ";
    else if (isOperator)   os << "[op] ";
    else                   os << "[fn] ";
    os << qualifiedName() << '(';
    for (std::size_t i = 0; i < params.size(); ++i) {
        if (i) os << ", ";
        const auto& p = params[i];
        if (p.isVarArg) { os << "..."; continue; }
        os << p.type.toString();
        if (!p.name.empty()) os << ' ' << p.name;
        if (!p.defaultValue.empty()) os << " = " << p.defaultValue;
    }
    os << ')';
    if (!isConstructor && !isDestructor) os << " -> " << returnType.toString();
    if (isConst)       os << " const";
    if (isNoexcept)    os << " noexcept";
    if (isOverride)    os << " override";
    if (isPureVirtual) os << " = 0";
    os << "  [linkage: " << (linkage == Linkage::C ? "C" : "C++") << "]\n";
}

void CVarDecl::print(std::ostream& os, int indent) const {
    os << ind(indent) << "[var] ";
    if (!ns.empty())        os << ns << "::";
    if (!classOwner.empty()) os << classOwner << "::";
    if (isExtern)    os << "extern ";
    if (isStatic)    os << "static ";
    if (isConstexpr) os << "constexpr ";
    else if (isConst) os << "const ";
    if (isInline)    os << "inline ";
    os << type.toString() << ' ' << name;
    if (!defaultValue.empty()) os << " = " << defaultValue;
    os << '\n';
}

void CStructDecl::print(std::ostream& os, int indent) const {
    os << ind(indent);
    if (isTemplate) os << "[template] ";
    os << '[' << kind << "] ";
    if (!ns.empty()) os << ns << "::";
    os << name;
    if (!bases.empty()) {
        os << " : ";
        for (std::size_t i = 0; i < bases.size(); ++i) {
            if (i) os << ", ";
            os << bases[i];
        }
    }
    if (isDefinition && !fields.empty()) {
        os << " {\n";
        for (const auto& f : fields) {
            os << ind(indent + 1);
            if (f.isStatic) os << "static ";
            if (f.isConst)  os << "const ";
            os << f.type.toString() << ' ' << f.name;
            if (f.isBitField) os << " : " << f.bitWidth;
            if (!f.defaultValue.empty()) os << " = " << f.defaultValue;
            os << '\n';
        }
        os << ind(indent) << '}';
    }
    os << '\n';
}

void CEnumDecl::print(std::ostream& os, int indent) const {
    os << ind(indent) << "[enum";
    if (isClass) os << " class";
    os << "] ";
    if (!ns.empty()) os << ns << "::";
    os << name;
    if (!underlying.empty()) os << " : " << underlying;
    if (!enumerators.empty()) {
        os << " {\n";
        for (const auto& [k, v] : enumerators) {
            os << ind(indent + 1) << k;
            if (!v.empty()) os << " = " << v;
            os << '\n';
        }
        os << ind(indent) << '}';
    }
    os << '\n';
}

void CTypedef::print(std::ostream& os, int indent) const {
    os << ind(indent) << (isUsing ? "[using] " : "[typedef] ");
    if (!ns.empty()) os << ns << "::";
    os << alias << " = " << underlyingType.toString() << '\n';
}

void CHeaderResult::print(std::ostream& os) const {
    os << "=== CHeaderResult: " << filePath << " ===\n\n";

    if (!errors.empty()) {
        os << "-- Warnings / Errors --\n";
        for (const auto& e : errors) os << "  ! " << e << '\n';
        os << '\n';
    }

    os << "-- Structs / Classes (" << structs.size() << ") --\n";
    for (const auto& s : structs) s.print(os, 1);

    os << "\n-- Enums (" << enums.size() << ") --\n";
    for (const auto& e : enums) e.print(os, 1);

    os << "\n-- Typedefs / Using (" << typedefs.size() << ") --\n";
    for (const auto& t : typedefs) t.print(os, 1);

    os << "\n-- Macro constants (" << constants.size() << ") --\n";
    for (const auto& v : constants) v.print(os, 1);

    os << "\n-- Variables (" << variables.size() << ") --\n";
    for (const auto& v : variables) v.print(os, 1);

    os << "\n-- Functions (" << functions.size() << ") --\n";
    for (const auto& f : functions) f.print(os, 1);

    os << '\n';
}

}

}
