// LiteralsInternal.h
// Shared includes and file-local helpers for the LiteralStatements.cpp split.
// Private to these files: include it only from the .cpp files next to it.
#pragma once
#include <omniscript/Statements/Statement.h>
#include <omniscript/Safety/SafeRegions.h>
#include <omniscript/Statements/LiteralStatements.h>
#include <omniscript/Statements/AccessStatements.h>   // MemberAccess (`can as` hook call)

#include <omniscript/Core/Core.h>
#include <omniscript/Core/utils.h>
#include <omniscript/Semantic/Symboltable.h>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Types/DerivedTypes.h>
#include <omniscript/Statements/Statement.h>

#include <omniscript/Expressions/LiteralExpressions.h>
#include <omniscript/Expressions/Expressions.h>
#include <omniscript/Expressions/CastExpression.h>

namespace Omniscript {

// ExpressionStatements.cpp: `can as T` conversion hook lookup (user struct/class VALUE types only).
bool hasOperatorMethod(SymbolTableType scope, const std::shared_ptr<Type>& t, const std::string& suffix);
std::string castHookSuffix(const std::shared_ptr<Type>& target, bool implicitHook);

namespace {
// Cascading casts: `x as T` may use a hook `can as C` and then widen C to T, when no C -> T information is lost.
struct NumInfo { int bits = 0; bool isFloat = false; bool isSigned = false; };

bool numInfoOf(Kind k, NumInfo& out) {
    switch (k) {
        case Kind::Int8:   out = {8,  false, true};  return true;
        case Kind::Int16:  out = {16, false, true};  return true;
        case Kind::Int32:  out = {32, false, true};  return true;
        case Kind::Int64:  out = {64, false, true};  return true;
        case Kind::UInt8:  out = {8,  false, false}; return true;
        case Kind::UInt16: out = {16, false, false}; return true;
        case Kind::UInt32: out = {32, false, false}; return true;
        case Kind::UInt64: out = {64, false, false}; return true;
        case Kind::Float:  out = {32, true,  true};  return true;
        case Kind::Double: out = {64, true,  true};  return true;
        default: return false;
    }
}

// True when every value of `from` is represented exactly by `to`.
bool widensLosslessly(Kind from, Kind to) {
    NumInfo f, t;
    if (from == to || !numInfoOf(from, f) || !numInfoOf(to, t)) return false;
    if (f.isFloat) return t.isFloat && t.bits > f.bits;                          // f32 -> f64
    if (t.isFloat) return f.bits < (t.bits == 64 ? 53 : 24);                     // ints up to 32 bits -> f64, up to 16 -> f32
    if (f.isSigned == t.isSigned) return t.bits > f.bits;                        // i16 -> i32, u8 -> u32
    return !f.isSigned && t.isSigned && t.bits > f.bits;                         // u8 -> i16 (never signed -> unsigned)
}
}  // namespace

// AssignmentsAndGetterStatements.cpp: re-points a parser-made UserDefinedType ("Closure") at the name the
// scope knows the type by ("I.Closure"), in place, through pointers/references/nullables.
void rebindUserTypeName(const std::shared_ptr<Type>& type, const SymbolTableType& scope);

    
bool isInterfaceName(const std::string& n);   // ParseObjects.cpp

// A negative integer converted to char32_t (`let c: char = -3;`) is far above U+10FFFF, and the UTF-32 encoders
// throw "Invalid UTF-32 codepoint" (BUG-006). Such a value is a raw byte / unit, not a code point: keep its low bits.
static bool isRawCharUnit(char32_t v) { return v > 0x10FFFF; }

std::string canonicalTypeName(const std::string& name);   // defined elsewhere (see CallStatement.cpp)

} //namespace Omniscript
