#include <omniscript/Core/utils.h>
#include <omniscript/Diagnostics/CompilationErrors.h>
#include <omniscript/Core/Console.h>
#include <omniscript/omniscript_pch.h>
#include <cstdlib>
#include <filesystem>
namespace fs = std::filesystem;

namespace Omniscript {

namespace {
std::filesystem::path g_toolchainRoot;
}

const std::filesystem::path& toolchainRoot() { return g_toolchainRoot; }
void setToolchainRoot(std::filesystem::path root) { g_toolchainRoot = std::move(root); }

std::string latestEdition(const std::filesystem::path& root) {
    std::error_code ec;
    const std::filesystem::path stdDir = root / "standard";
    if (!std::filesystem::is_directory(stdDir, ec)) return "";

    std::string best;
    int bestNum = -1;
    for (const auto& entry : std::filesystem::directory_iterator(stdDir, ec)) {
        if (!entry.is_directory(ec)) continue;
        const std::string name = entry.path().filename().string();
        if (name.empty() ||
            !std::all_of(name.begin(), name.end(),
                         [](char c){ return std::isdigit(static_cast<unsigned char>(c)); }))
            continue;
        const int n = std::stoi(name);
        if (n > bestNum) { bestNum = n; best = name; }
    }
    return best;
}

fs::path findToolchainRoot(const char* argv0) {
    std::error_code ec;

    // 1. Explicit override (useful for CI, dev builds, unusual layouts).
    if (const char* env = std::getenv("OMNISCRIPT_ROOT")) {
        fs::path p(env);
        if (fs::is_directory(p / "standard", ec)) return fs::canonical(p, ec);
    }

    // 2. Walk up from the executable until we see standard/.
    fs::path exe = fs::canonical(argv0, ec);
    if (ec) exe = fs::absolute(argv0, ec);
    for (fs::path p = exe.parent_path(); !p.empty(); p = p.parent_path()) {
        if (fs::is_directory(p / "standard", ec)) return p;
        if (p == p.parent_path()) break;   // reached filesystem root
    }

    // 3. Last resort: cwd (preserves current behavior when nothing else works).
    return fs::current_path(ec);
}

//Converts a string to lower case
std::string toLowerCaseString(const std::string &source) {
    std::string lowerCaseString;

    for (char ch: source) {
        lowerCaseString += tolower(ch);
    }

    return lowerCaseString;
}

//Converts a string to uppercase
std::string toUpperCaseString(const std::string &source) {
    std::string upperCaseString;

    for (char ch: source) {
        upperCaseString += toupper(ch);
    }

    return upperCaseString;
}

// Show debug section using Console
void showDebugSection(std::string nameOfSection) {
    std::string separator(nameOfSection.length(), '=');

    DEBUG_LOG("");  // Blank line for separation
    DEBUG_LOG(nameOfSection);
    DEBUG_LOG(separator);
}

// Show a debug statement
void showDebugStatement(std::string statement) {
    DEBUG_LOG(statement);
}

// Get a statement showing the current line and column of the token for debugging
std::string getLineAndColumnStatementFor(Token token) {
    // Assuming the token has getLine() and getColumn() methods that return integers
    int line = token.getLine();
    int column = token.getColumn();
    
    // Format the output string with the line and column information
    return "at line: " + std::to_string(line) + ", column: " + std::to_string(column);
}

// Compare 
// Utility function to compare the SymbolVariant types



// A function to convert ValueType to a string representation
// std::string valueToString(const SymbolTable::ValueType& value, int indentLevel) {
//     return std::visit([indentLevel](const auto& arg) -> std::string {
//         using T = std::decay_t<decltype(arg)>;

//         if constexpr (std::is_same_v<T, std::string>) {
//             return "\"" + arg + "\"";
//         } // else if constexpr (std::is_same_v<T, std::shared_ptr<Function>>) {
//             // return arg ? arg->toString(indentLevel) : "[Function]";
//         // }
//         else if constexpr (std::is_same_v<T, std::shared_ptr<Array>>) {
//             return arg ? arg->toString(indentLevel) : "[null array]";
//         } else if constexpr (std::is_same_v<T, std::shared_ptr<Object>>) {
//             return arg ? arg->toString(indentLevel) : "[null object]";
//         } else if constexpr (std::is_same_v<T, std::shared_ptr<Statement>>) {
//             // Dereference the shared pointer to access the actual Statement object
//             auto& stmt = *arg;

//             // Check the exact type of the statement object using dynamic_cast
//             if (dynamic_cast<Literal*>(&stmt)) {
//                 return "[Literal Statement]";
//             } 
//             // else if (dynamic_cast<Assignment*>(&stmt)) {
//                 // return "[Assignment Statement]";
//             // } 
//             // else if (dynamic_cast<ConstantAssignment*>(&stmt)) {
//             //     return "[Constant Assignment Statement]";
//             // }
//             else if (dynamic_cast<GenericAssignment*>(&stmt)) {
//                 return "[Generic Assignment Statement]";
//             } else if (dynamic_cast<GetVariable*>(&stmt)) {
//                 return "[Get Variable Statement]";
//             } else if (dynamic_cast<BlockStatement*>(&stmt)) {
//                 return "[Block Statement]";
//             } else if (dynamic_cast<ObjectConstructorStatement*>(&stmt)) {
//                 return "[Object Constructor Statement]";
//             } else if (dynamic_cast<ObjectDestructorStatement*>(&stmt)) {
//                 return "[Object Destructor Statement]";
//             } else if (dynamic_cast<ReturnStatement*>(&stmt)) {
//                 return "[Return Statement]";
//             } else if (dynamic_cast<FunctionCallStatement*>(&stmt)) {
//                 return "[Function Call Statement]";
//             } else if (dynamic_cast<IfStatement*>(&stmt)) {
//                 return "[If Statement]";
//             } else if (dynamic_cast<UnaryExpression*>(&stmt)) {
//                 return "[Unary Expression Statement]";
//             } else if (dynamic_cast<BinaryExpression*>(&stmt)) {
//                 return "[Binary Expression Statement]";
//             } else if (dynamic_cast<TernaryExpression*>(&stmt)) {
//                 return "[Tenary Expression Statement]";
//             } else if (dynamic_cast<BreakStatement*>(&stmt)) {
//                 return "[Break Statement]";
//             } else if (dynamic_cast<ContinueStatement*>(&stmt)) {
//                 return "[Continue Statement]";
//             } else if (dynamic_cast<WhileStatement*>(&stmt)) {
//                 return "[While Statement]";
//             } else if (dynamic_cast<ForLoop*>(&stmt)) {
//                 return "[For loop]";
//             } else if (dynamic_cast<CallMethod*>(&stmt)) {
//                 return "[Method call]";
//             } else if (dynamic_cast<GetProperty*>(&stmt)) {
//                 return "[Property call]";
//             } else {
//                 return "[Unknown Statement Type]";
//             }
//         } else if constexpr (std::is_same_v<T, bool>) {
//             return arg ? "true" : "false";
//         } else if constexpr (std::is_same_v<T, std::vector<SymbolTable::ValueType>>) {
//             // Convert std::vector<ValueType> to string with indentation
//             std::string result = "[";
//             for (size_t i = 0; i < arg.size(); ++i) {
//                 result += valueToString(arg[i], indentLevel + 1);
//                 if (i < arg.size() - 1) {
//                     result += ", ";
//                 }
//             }
//             result += "]";
//             return result;
//         } else if constexpr (std::is_same_v<T, std::vector<std::shared_ptr<Statement>>>) {
//             // Convert std::vector<ValueType> to string with indentation
//             std::string result = "[";
//             for (size_t i = 0; i < arg.size(); ++i) {
//                 result += valueToString(arg[i], indentLevel + 1);
//                 if (i < arg.size() - 1) {
//                     result += ", ";
//                 }
//             }
//             result += "]";
//             return result;
//         } else if constexpr (std::is_arithmetic_v<T>) {
//             return std::to_string(arg);
//         } else if constexpr (std::is_pointer_v<T>) {
//             return "[Pointer: " + std::to_string(reinterpret_cast<intptr_t>(arg)) + "]";
//         } else if constexpr (std::is_null_pointer_v<T>) {
//             return "nullptr";
//         } else {
//             return "[Unknown Type]";
//         }
//     }, value);
// }

// std::string valueToString(const std::vector<SymbolTable::ValueType>& args, int indentLevel) {
//     std::string result;
//     for (const auto& arg : args) {
//         result += valueToString(arg);
//     }
//     return result;
// }

// Check if a variant's value is true
// bool isTruthy(const SymbolTable::ValueType& value) {
//     return std::visit([](const auto& val) -> bool {
//         using T = std::decay_t<decltype(val)>;

//         if constexpr (std::is_same_v<T, std::string>) {
//             // Non-empty strings are truthy
//             return !val.empty();
//         } else if constexpr (std::is_same_v<T, bool>) {
//             // Boolean values directly determine truthiness
//             return val;
//         } else if constexpr (std::is_same_v<T, std::shared_ptr<Array>>) {
//             // Shared pointers to arrays are truthy if not null
//             return static_cast<bool>(val);
//         } else if constexpr (std::is_same_v<T, std::shared_ptr<Statement>>) {
//             // Shared pointers to statements are truthy if not null
//             return static_cast<bool>(val);
//         } else if constexpr (std::is_same_v<T, std::vector<std::shared_ptr<Statement>>>) {
//             // Vectors of statements are truthy if non-empty
//             return !val.empty();
//         } else if constexpr (std::is_same_v<T, std::shared_ptr<Object>>) {
//             // Shared pointers to objects are truthy if not null
//             return static_cast<bool>(val);
//         } else if constexpr (std::is_same_v<T, std::vector<std::shared_ptr<Object>>>) {
//             // Vectors of objects are truthy if non-empty
//             return !val.empty();
//         } else if constexpr (std::is_arithmetic_v<T>) {
//             // Numeric values are truthy if non-zero
//             return true;
//         } else if constexpr (std::is_same_v<T, void*>) {
//             // Void pointers are truthy if not null
//             return val != nullptr;
//         } else {
//             // Default case: unsupported types are considered falsey
//             return false;
//         }
//     }, value);
// }

// Platform-independent utility for sleep
void sleep_ms(int milliseconds) {
    std::this_thread::sleep_for(std::chrono::milliseconds(milliseconds));
}

// Utility function to convert std::any to ValueType
// SymbolTable::ValueType convertToValueType(const std::any& anyValue) {
//     try {
//         // Check type and cast appropriately
//         if (anyValue.type() == typeid(std::string)) {
//             return std::any_cast<std::string>(anyValue);
//         } else if (anyValue.type() == typeid(int)) {
//             return std::any_cast<int>(anyValue);
//         } else if (anyValue.type() == typeid(unsigned int)) {
//             return std::any_cast<unsigned int>(anyValue);
//         } else if (anyValue.type() == typeid(long)) {
//             return std::any_cast<long>(anyValue);
//         } else if (anyValue.type() == typeid(unsigned long)) {
//             return std::any_cast<unsigned long>(anyValue);
//         } else if (anyValue.type() == typeid(long long)) {
//             return std::any_cast<long long>(anyValue);
//         } else if (anyValue.type() == typeid(unsigned long long)) {
//             return std::any_cast<unsigned long long>(anyValue);
//         } else if (anyValue.type() == typeid(float)) {
//             return std::any_cast<float>(anyValue);
//         } else if (anyValue.type() == typeid(double)) {
//             return std::any_cast<double>(anyValue);
//         } else if (anyValue.type() == typeid(long double)) {
//             return std::any_cast<long double>(anyValue);
//         } else if (anyValue.type() == typeid(bool)) {
//             return std::any_cast<bool>(anyValue);
//         } else if (anyValue.type() == typeid(char)) {
//             return std::any_cast<char>(anyValue);
//         } else if (anyValue.type() == typeid(std::vector<char>)) {
//             return std::any_cast<std::vector<char>>(anyValue);
//         } else if (anyValue.type() == typeid(std::shared_ptr<std::vector<int>>)) {
//             return std::any_cast<std::shared_ptr<std::vector<int>>>(anyValue);
//         } else if (anyValue.type() == typeid(std::shared_ptr<std::string>)) {
//             return std::any_cast<std::shared_ptr<std::string>>(anyValue);
//         } else if (anyValue.type() == typeid(std::shared_ptr<void>)) {
//             return std::any_cast<std::shared_ptr<void>>(anyValue);
//         } else if (anyValue.type() == typeid(std::nullptr_t)) {
//             return nullptr;
//         }

//         // If the type is not recognized, throw an exception
//         throw std::runtime_error("Unsupported type in std::any.");
//     } catch (const std::bad_any_cast& e) {
//         std::cerr << "Failed to cast std::any: " << e.what() << std::endl;
//         throw; // rethrow the exception
//     }
// }

// std::shared_ptr<Object> primitiveToObject(const SymbolTable::ValueType &objectValue) {
//     std::shared_ptr<Object> baseObject;

//     // Handle integer types
//     // if (auto shortValue = std::get_if<short>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*shortValue);
//     // } else if (auto ushortValue = std::get_if<unsigned short>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*ushortValue);
//     // } else
//     // if (auto intValue = std::get_if<int>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*intValue);
//     // } else if (auto uintValue = std::get_if<unsigned int>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*uintValue);
//     // } else if (auto longValue = std::get_if<long>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*longValue);
//     // } else if (auto ulongValue = std::get_if<unsigned long>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*ulongValue);
//     // } else if (auto longLongValue = std::get_if<long long>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*longLongValue);
//     // } else if (auto ulongLongValue = std::get_if<unsigned long long>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*ulongLongValue);
//     // }

//     // // Handle floating-point types
//     // else if (auto floatValue = std::get_if<float>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*floatValue);
//     // } else if (auto doubleValue = std::get_if<double>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*doubleValue);
//     // } else if (auto longDoubleValue = std::get_if<long double>(&objectValue)) {
//     //     baseObject = std::make_shared<Number>(*longDoubleValue);
//     // }

//     // Handle string type
//     // else if (auto stringValue = std::get_if<std::string>(&objectValue)) {
//     //     baseObject = std::make_shared<String>(*stringValue);
//     // }

//     // Handle boolean type
//     // else 
//     if (auto boolValue = std::get_if<bool>(&objectValue)) {
//         baseObject = std::make_shared<Boolean>(*boolValue);
//     }

//     // Handle objects
//     else if (auto obj = std::get_if<std::shared_ptr<Object>>(&objectValue)) {
//         return *obj;
//     }

//     // Handle Array
//     else if (auto obj = std::get_if<std::shared_ptr<Array>>(&objectValue)) {
//         return *obj;
//     }

//     else if (auto obj = std::get_if<std::shared_ptr<Namespace>>(&objectValue)) {
//         return *obj;
//     }

//     // Handle unsupported types
//     else {
//         throw std::runtime_error("Invalid base object type for method call." + valueToString(objectValue));
//     }

//     return baseObject;
// }

// float toFloat(const SymbolTable::ValueType& value) {
//     return std::visit([&value](auto&& arg) -> float { // Capture 'value' by reference
//         using T = std::decay_t<decltype(arg)>;
//         if constexpr (std::is_same_v<T, int>) {
//             return static_cast<float>(arg); // Convert int to float
//         } else if constexpr (std::is_same_v<T, float>) {
//             return arg; // Return float as is
//         } else {
//             console.error("Unsupported type for toFloat: " + valueToString(value));
//             return 0.0f; // Default fallback
//         }
//     }, value);
// }


// bool isEnum(const SymbolTable::ValueType& value) {
//     return std::visit([](auto&& value) {
//         using T = std::decay_t<decltype(value)>;
//         if constexpr (std::is_enum<T>::value) {
//             return true;
//         }
//         return false;
//     }, value);
// }


// // Function to check if a ValueType is a Number
// bool isNumber(const SymbolTable::ValueType& value) {
//     return std::visit([](auto&& arg) -> bool {
//         using T = std::decay_t<decltype(arg)>;
//         return std::is_same_v<T, SymbolTable::Numbers>;
//     }, value);
// }

// Function to check if a ValueType is a String
// bool isString(const SymbolTable::ValueType& value) {
//     return std::visit([](auto&& arg) -> bool {
//         using T = std::decay_t<decltype(arg)>;
//         return std::is_same_v<T, SymbolTable::String>;
//     }, value);
// }

// // Function to check if a ValueType is a Primitive
// bool isPrimitive(const SymbolTable::ValueType& value) {
//     return std::visit([](auto&& arg) -> bool {
//         using T = std::decay_t<decltype(arg)>;
//         return isNumber(arg) || isString(arg) || std::is_same_v<T, bool>;
//     }, value);
// }

std::string readFile(const std::string& path) {
    std::ifstream file(path);
    if (!file) {
        throw Omniscript::CompilationFailed("Could not open file '" + path + "'",
                                            "Check that the path is correct, the file exists and you have permission to read it.");
    }

    std::stringstream buffer;
    buffer << file.rdbuf();
    std::string content = buffer.str();

    return content;
}

std::string joinSet(const std::unordered_set<std::string>& members) {
    std::ostringstream oss;
    for (auto it = members.begin(); it != members.end(); ++it) {
        if (it != members.begin()) {
            oss << ", ";
        }
        oss << *it;
    }
    return oss.str();
}

std::string joinMapKeys(const std::unordered_map<std::string, std::string>& map) {
    if (map.empty()) return "";
    
    std::string result;
    for (const auto& pair : map) {
        if (!result.empty()) result += ", ";
        result += pair.first;
    }
    return result;
}

std::string join(const std::vector<std::string>& vec, const std::string& delimiter) {
    if (vec.empty()) return "";
    return std::accumulate(std::next(vec.begin()), vec.end(), vec[0],
        [&delimiter](const std::string& a, const std::string& b) {
            return a + delimiter + b;
        });
}

std::u32string utf8_to_utf32(const std::string& input) {
    std::u32string result;
    size_t i = 0;
    while (i < input.size()) {
        uint32_t codepoint = 0;
        unsigned char c = input[i];
        if ((c & 0x80) == 0) { // 1-byte sequence
            codepoint = c;
            i += 1;
        } else if ((c & 0xE0) == 0xC0) { // 2-byte sequence
            if (i + 1 >= input.size()) {
                throw std::runtime_error("Invalid UTF-8: truncated 2-byte sequence");
            }
            if ((input[i+1] & 0xC0) != 0x80) {
                throw std::runtime_error("Invalid UTF-8: invalid continuation byte in 2-byte sequence");
            }
            codepoint = ((input[i] & 0x1F) << 6) | (input[i+1] & 0x3F);
            if (codepoint < 0x80) {
                throw std::runtime_error("Invalid UTF-8: overlong encoding in 2-byte sequence");
            }
            i += 2;
        } else if ((c & 0xF0) == 0xE0) { // 3-byte sequence
            if (i + 2 >= input.size()) {
                throw std::runtime_error("Invalid UTF-8: truncated 3-byte sequence");
            }
            if ((input[i+1] & 0xC0) != 0x80 || (input[i+2] & 0xC0) != 0x80) {
                throw std::runtime_error("Invalid UTF-8: invalid continuation bytes in 3-byte sequence");
            }
            codepoint = ((input[i] & 0x0F) << 12) | ((input[i+1] & 0x3F) << 6) | (input[i+2] & 0x3F);
            if (codepoint < 0x800) {
                throw std::runtime_error("Invalid UTF-8: overlong encoding in 3-byte sequence");
            }
            i += 3;
        } else if ((c & 0xF8) == 0xF0) { // 4-byte sequence
            if (i + 3 >= input.size()) {
                throw std::runtime_error("Invalid UTF-8: truncated 4-byte sequence");
            }
            if ((input[i+1] & 0xC0) != 0x80 || (input[i+2] & 0xC0) != 0x80 || (input[i+3] & 0xC0) != 0x80) {
                throw std::runtime_error("Invalid UTF-8: invalid continuation bytes in 4-byte sequence");
            }
            codepoint = ((input[i] & 0x07) << 18) | ((input[i+1] & 0x3F) << 12) | ((input[i+2] & 0x3F) << 6) | (input[i+3] & 0x3F);
            if (codepoint < 0x10000 || codepoint > 0x10FFFF) {
                throw std::runtime_error("Invalid UTF-8: codepoint out of range in 4-byte sequence");
            }
            i += 4;
        } else {
            throw std::runtime_error("Invalid UTF-8: invalid leading byte");
        }
        // Check for surrogate codepoints
        if (codepoint >= 0xD800 && codepoint <= 0xDFFF) {
            throw std::runtime_error("Invalid UTF-8: surrogate codepoint encountered");
        }
        result.push_back(codepoint);
    }
    return result;
}

std::string utf32_to_utf8(const std::u32string& input) {
    std::string result;
    for (uint32_t cp : input) {
        if (cp > 0x10FFFF) {
            throw std::runtime_error("Invalid UTF-32 codepoint: exceeds maximum value 0x10FFFF");
        }
        if (cp >= 0xD800 && cp <= 0xDFFF) {
            throw std::runtime_error("Invalid UTF-32 codepoint: surrogate value");
        }
        if (cp <= 0x7F) {
            result += static_cast<char>(cp);
        } else if (cp <= 0x7FF) {
            result += static_cast<char>(0xC0 | (cp >> 6));
            result += static_cast<char>(0x80 | (cp & 0x3F));
        } else if (cp <= 0xFFFF) {
            result += static_cast<char>(0xE0 | (cp >> 12));
            result += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            result += static_cast<char>(0x80 | (cp & 0x3F));
        } else {
            result += static_cast<char>(0xF0 | (cp >> 18));
            result += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
            result += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            result += static_cast<char>(0x80 | (cp & 0x3F));
        }
    }
    return result;
}

// Convert a UTF-32 string to UTF-16.
// Throws on code points outside BMP (> 0x10FFFF) or surrogate range.
std::u16string utf32_to_utf16(const std::u32string& input) {
    std::u16string result;
    result.reserve(input.size());
    for (char32_t cp : input) {
        if (cp > 0x10FFFF) {
            throw std::runtime_error("Invalid UTF-32 codepoint: exceeds 0x10FFFF");
        }
        if (cp >= 0xD800 && cp <= 0xDFFF) {
            throw std::runtime_error("Invalid UTF-32 codepoint: surrogate half");
        }
        if (cp <= 0xFFFF) {
            // Direct BMP code point
            result.push_back(static_cast<char16_t>(cp));
        } else {
            // Encode as surrogate pair
            cp -= 0x10000;
            char16_t high = static_cast<char16_t>((cp >> 10) + 0xD800);
            char16_t low  = static_cast<char16_t>((cp & 0x3FF) + 0xDC00);
            result.push_back(high);
            result.push_back(low);
        }
    }
    return result;
}

// Convert a UTF-16 string to UTF-32.
// Throws on unmatched surrogates.
std::u32string utf16_to_utf32(const std::u16string& input) {
    std::u32string result;
    result.reserve(input.size());
    size_t i = 0;
    while (i < input.size()) {
        char16_t w1 = input[i++];
        if (w1 >= 0xD800 && w1 <= 0xDBFF) {
            // High surrogate; must be followed by low surrogate
            if (i >= input.size()) {
                throw std::runtime_error("Invalid UTF-16: dangling high surrogate");
            }
            char16_t w2 = input[i++];
            if (!(w2 >= 0xDC00 && w2 <= 0xDFFF)) {
                throw std::runtime_error("Invalid UTF-16: invalid low surrogate");
            }
            char32_t cp = ((static_cast<char32_t>(w1 - 0xD800) << 10)
                         |  (static_cast<char32_t>(w2 - 0xDC00)))
                         + 0x10000;
            result.push_back(cp);
        } else if (w1 >= 0xDC00 && w1 <= 0xDFFF) {
            // Unmatched low surrogate
            throw std::runtime_error("Invalid UTF-16: dangling low surrogate");
        } else {
            // BMP code point
            result.push_back(static_cast<char32_t>(w1));
        }
    }
    return result;
}

std::u16string utf8_to_utf16(const std::string& utf8str) {
    return utf32_to_utf16(utf8_to_utf32(utf8str));
}

std::string utf16_to_utf8(const std::u16string& utf16str) {
    return utf32_to_utf8(utf16_to_utf32(utf16str));
}

} // namespace Omniscript