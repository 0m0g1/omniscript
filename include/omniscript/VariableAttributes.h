#pragma once
// Place at include/omniscript/VariableAttributes.h
//
// Per-variable attributes recorded by the parser and read by the code generator, keyed by variable NAME
// (same pattern as the packed-struct and interrupt/naked tables). Because the key is just the name, every
// variable called `buf` in the program gets the alignment of any `buf` declared with align(N): that can
// only over-align, never mis-align.
#include <string>
#include <unordered_map>

namespace Omniscript {

inline std::unordered_map<std::string, unsigned>& variableAlignmentRegistry() {
    static std::unordered_map<std::string, unsigned> table;
    return table;
}

// Requested alignment in bytes for a variable, or 0 when none was requested.
inline unsigned variableAlignment(const std::string& name) {
    auto& t = variableAlignmentRegistry();
    auto it = t.find(name);
    return it == t.end() ? 0u : it->second;
}

} // namespace Omniscript
