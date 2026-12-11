#pragma once
//Includes
#include <filesystem>          // add — needed for std::filesystem::path
// #include <string>
#include <omniscript/omniscript_pch.h>
#include <omniscript/Frontend/Tokens.h>

namespace Omniscript {

// --- Toolchain root resolution --------------------------------------------
// findToolchainRoot is defined in omniscriptutils.cpp. It returns the directory
// that contains "standard/" — from OMNISCRIPT_ROOT, else by walking up from the
// executable path, else cwd. toolchainRoot()/setToolchainRoot() are the shared
// read/write accessors so every TU (module resolver, include resolution, ...)
// agrees on one root.
std::filesystem::path findToolchainRoot(const char* argv0);
const std::filesystem::path& toolchainRoot();
void setToolchainRoot(std::filesystem::path root);

// Highest numeric subdirectory under <root>/standard/, or "" if none.
// Shared by StdSource::resolve and resolveSourcePath so `std/` and
// `standard/` both default to the same edition.
std::string latestEdition(const std::filesystem::path& root);
// -------------------------------------------------------------------------

// Utility function declerations
std::string toUpperCaseString(const std::string &source);
std::string toLowerCaseString(const std::string &source);
void showDebugSection(std::string nameOfSection);
void showDebugStatement(std::string statement);
// std::string valueToString(const SymbolTable::ValueType& value, int indentLevel = 0);
// std::string valueToString(const std::vector<SymbolTable::ValueType>& args, int indentLevel = 0);
std::string getLineAndColumnStatementFor(Token token);
// std::shared_ptr<Object> primitiveToObject(const SymbolTable::ValueType &obj);

// bool isTruthy(const SymbolTable::ValueType& value);
void sleep_ms(int milliseconds);
// float toFloat(const SymbolTable::ValueType& value);
// bool isNumber(const SymbolTable::ValueType& value);
// bool isString(const SymbolTable::ValueType& value);
// bool isPrimitive(const SymbolTable::ValueType& value);
// SymbolTable::ValueType convertToValueType(const std::any& anyValue);
std::string readFile(const std::string& path);
std::string joinSet(const std::unordered_set<std::string>& members);
std::string joinMapKeys(const std::unordered_map<std::string, std::string>& map);
std::string join(const std::vector<std::string>& vec, const std::string& delimiter);

std::u32string utf8_to_utf32(const std::string& utf8str);
std::string utf32_to_utf8(const std::u32string& utf32str);
std::u16string utf8_to_utf16(const std::string& utf8str);
std::string utf16_to_utf8(const std::u16string& utf16str);
std::u16string utf32_to_utf16(const std::u32string& input);
std::u32string utf16_to_utf32(const std::u16string& input);

} // namespace Omniscript
