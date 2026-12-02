// src/omniscript/extern/ClangHeaderParser.cpp
//
// libclang-backed header parser. See ClangHeaderParser.h.
//
// libclang is loaded at run time, so Osengine neither links against it nor needs it to start.
// The clang-c headers are only used for type and constant definitions; if they are not on the
// include path this file compiles to a stub that reports "unavailable".

#include <omniscript/extern/ClangHeaderParser.h>

#include <algorithm>
#include <cctype>
#include <map>
#include <cstdint>
#include <cerrno>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <mutex>
#include <set>
#include <sstream>
#include <unordered_map>

#if defined(__has_include)
#  if __has_include(<clang-c/Index.h>)
#    define OS_HAVE_CLANG_C 1
#  endif
#endif

#ifdef OS_HAVE_CLANG_C
#  include <clang-c/Index.h>
#endif

#ifdef _WIN32
#  ifndef WIN32_LEAN_AND_MEAN
#    define WIN32_LEAN_AND_MEAN
#  endif
#  include <windows.h>
#else
#  include <dlfcn.h>
#endif

namespace fs = std::filesystem;

namespace Omniscript {
namespace extern_support {

ClangHeaderParser::ClangHeaderParser(std::string filePath, Options opts)
    : m_path(std::move(filePath)), m_opts(std::move(opts)) {}

#ifndef OS_HAVE_CLANG_C

bool        ClangHeaderParser::available() { return false; }
std::string ClangHeaderParser::unavailableReason() {
    return "Osengine was built without the clang-c headers (dependencies/llvm/include/clang-c)";
}
bool ClangHeaderParser::parse(CHeaderResult&) { return false; }

#else

namespace {

// =============================================================================
// Dynamic loading
// =============================================================================

#define OS_CLANG_FUNCS(X) \
    X(clang_createIndex) X(clang_disposeIndex) X(clang_parseTranslationUnit2) X(clang_disposeTranslationUnit) \
    X(clang_getTranslationUnitCursor) X(clang_visitChildren) X(clang_getCursorKind) X(clang_getCursorSpelling) \
    X(clang_getCString) X(clang_disposeString) X(clang_getCursorType) X(clang_getCursorResultType) \
    X(clang_isConstQualifiedType) X(clang_getPointeeType) X(clang_getCanonicalType) X(clang_Type_getNamedType) \
    X(clang_Type_getModifiedType) X(clang_getTypeDeclaration) X(clang_getTypedefDeclUnderlyingType) \
    X(clang_getArrayElementType) X(clang_getArraySize) X(clang_getElementType) \
    X(clang_Cursor_getNumArguments) X(clang_Cursor_getArgument) X(clang_isFunctionTypeVariadic) \
    X(clang_Cursor_getStorageClass) X(clang_Cursor_isFunctionInlined) X(clang_getCursorLocation) \
    X(clang_Location_isFromMainFile) X(clang_getEnumConstantDeclValue) X(clang_getEnumConstantDeclUnsignedValue) \
    X(clang_getEnumDeclIntegerType) X(clang_EnumDecl_isScoped) X(clang_Type_getSizeOf) X(clang_Cursor_isBitField) \
    X(clang_getFieldDeclBitWidth) X(clang_isCursorDefinition) X(clang_getCursorDefinition) X(clang_Cursor_isNull) \
    X(clang_getCursorUSR) X(clang_getNumDiagnostics) X(clang_getDiagnostic) X(clang_getDiagnosticSeverity) \
    X(clang_formatDiagnostic) X(clang_defaultDiagnosticDisplayOptions) X(clang_disposeDiagnostic) \
    X(clang_getInclusions) X(clang_getFileName) X(clang_Cursor_Evaluate) X(clang_EvalResult_getKind) \
    X(clang_EvalResult_getAsLongLong) X(clang_EvalResult_getAsUnsigned) X(clang_EvalResult_isUnsignedInt) \
    X(clang_EvalResult_getAsDouble) X(clang_EvalResult_getAsStr) X(clang_EvalResult_dispose) \
    X(clang_Cursor_isMacroFunctionLike) X(clang_Cursor_isMacroBuiltin) X(clang_getCursorExtent) X(clang_tokenize) \
    X(clang_disposeTokens) X(clang_getTokenSpelling) X(clang_getTokenKind) X(clang_getCXXAccessSpecifier) \
    X(clang_CXXMethod_isStatic) X(clang_CXXMethod_isVirtual) X(clang_CXXMethod_isPureVirtual) \
    X(clang_CXXMethod_isConst) X(clang_equalCursors) X(clang_getTypeSpelling) \
    X(clang_Type_getAlignOf) X(clang_Location_isInSystemHeader) X(clang_getSpellingLocation)

struct Api {
#define X(n) decltype(&::n) n = nullptr;
    OS_CLANG_FUNCS(X)
#undef X
    // Optional (libclang >= 7): lets us ignore sizes of records that failed to parse (missing includes).
    unsigned  (*invalidDecl)(CXCursor) = nullptr;
    bool        ok = false;
    std::string error;
};

#ifdef _WIN32
using LibHandle = HMODULE;
LibHandle openLib(const std::string& p, std::string& err) {
    HMODULE h = p.find_first_of("\\/") != std::string::npos
                    ? LoadLibraryExA(p.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH)
                    : LoadLibraryA(p.c_str());
    if (!h) err += "  " + p + ": Windows error " + std::to_string(GetLastError()) + "\n";
    return h;
}
void* symbol(LibHandle h, const char* n) { return reinterpret_cast<void*>(GetProcAddress(h, n)); }
#else
using LibHandle = void*;
LibHandle openLib(const std::string& p, std::string& err) {
    void* h = dlopen(p.c_str(), RTLD_NOW | RTLD_LOCAL);
    if (!h) { const char* e = dlerror(); err += "  " + p + ": " + (e ? e : "failed") + "\n"; }
    return h;
}
void* symbol(LibHandle h, const char* n) { return dlsym(h, n); }
#endif

fs::path exeDir() {
#ifdef _WIN32
    char buf[MAX_PATH * 4];
    DWORD n = GetModuleFileNameA(nullptr, buf, sizeof(buf));
    return n ? fs::path(std::string(buf, n)).parent_path() : fs::path();
#else
    std::error_code ec;
    fs::path p = fs::read_symlink("/proc/self/exe", ec);
    return ec ? fs::path() : p.parent_path();
#endif
}

Api& api() {
    static Api a;
    static std::once_flag once;
    std::call_once(once, [] {
        std::vector<std::string> names;
        if (const char* env = std::getenv("OMNISCRIPT_LIBCLANG")) names.emplace_back(env);
        const fs::path dir = exeDir();
#ifdef _WIN32
        if (!dir.empty()) names.push_back((dir / "libclang.dll").string());
        names.push_back("libclang.dll");
#else
        if (!dir.empty()) names.push_back((dir / "libclang.so").string());
        for (const char* n : {"libclang.so", "libclang.so.1", "libclang-20.so.1", "libclang-19.so.1", "libclang-18.so.1",
                              "libclang-17.so.1", "libclang-16.so.1", "libclang.dylib"})
            names.emplace_back(n);
#endif
        std::string err;
        LibHandle h{};
        for (const auto& n : names) { if ((h = openLib(n, err))) break; }
        if (!h) {
            a.error = "libclang could not be loaded. Tried:\n" + err +
                      "Put libclang.dll (and the libclang-cpp / libLLVM DLLs it needs) next to Osengine.exe, "
                      "or set OMNISCRIPT_LIBCLANG to its full path.";
            return;
        }
#define X(n) a.n = reinterpret_cast<decltype(a.n)>(symbol(h, #n)); if (!a.n) missing += std::string(" ") + #n;
        std::string missing;
        OS_CLANG_FUNCS(X)
#undef X
        if (!missing.empty()) { a.error = "libclang is too old; missing:" + missing; return; }
        a.invalidDecl = reinterpret_cast<unsigned (*)(CXCursor)>(symbol(h, "clang_isInvalidDeclaration"));
        a.ok = true;
    });
    return a;
}

// =============================================================================
// Small helpers
// =============================================================================

#define A (api())

std::string str(CXString s) {
    const char* c = A.clang_getCString(s);
    std::string r = c ? c : "";
    A.clang_disposeString(s);
    return r;
}
std::string spelling(CXCursor c) { return str(A.clang_getCursorSpelling(c)); }
std::string usr(CXCursor c)      { return str(A.clang_getCursorUSR(c)); }

bool isAnonName(const std::string& s) {
    return s.empty() || s[0] == '(' || s.find("(unnamed") != std::string::npos || s.find("(anonymous") != std::string::npos;
}
std::string joinNs(const std::string& a, const std::string& b) { return a.empty() ? b : (b.empty() ? a : a + "::" + b); }


bool isFixedWidthTypedef(const std::string& n) {
    static const std::set<std::string> k = {
        "int8_t","int16_t","int32_t","int64_t","uint8_t","uint16_t","uint32_t","uint64_t",
        "size_t","ssize_t","ptrdiff_t","intptr_t","uintptr_t","wchar_t","char16_t","char32_t"
    };
    return k.count(n) != 0;
}

bool isUnsignedKind(CXTypeKind k) {
    return k == CXType_Bool || k == CXType_UChar || k == CXType_UShort || k == CXType_UInt || k == CXType_ULong ||
           k == CXType_ULongLong || k == CXType_UInt128 || k == CXType_Char_U || k == CXType_Char16 || k == CXType_Char32;
}

// =============================================================================
// Parse state
// =============================================================================

// Integer value of an object-like macro with C typing (width and signedness), so that things like
// (~0U), (~0ULL), (1ULL << 40) or 0xFFFFFFFF keep their real value and type.
struct Num { std::uint64_t v = 0; int bits = 32; bool uns = false; };

struct Ctx {
    CHeaderResult*                                   result = nullptr;
    CXTranslationUnit                                tu{};
    std::unordered_map<std::string, std::string>     preferred;   // record/enum USR -> typedef name
    std::set<std::string>                            seenFn, seenVar, seenStruct, seenEnum, seenTypedef;
    std::unordered_map<std::string, std::pair<std::string, std::string>> macros; // name -> (value, base type)
    bool                                             pass1 = false;
    bool                                             sawUnsupported = false;
    std::set<std::string>                            warned;
    std::map<std::string, Num>                       macroNums;   // integer-valued macros seen so far
    std::vector<std::string>                         roots;       // normalized project directory trees ("/"-terminated)
    std::unordered_map<CXFile, bool>                 fileOk;      // per-file cache for wanted()
};

// Path normalisation used to decide whether an included file belongs to the project.
std::string normPath(const fs::path& p) {
    std::error_code ec;
    fs::path a = fs::absolute(p, ec);
    std::string s = (ec ? p : a).lexically_normal().generic_string();
#ifdef _WIN32
    std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
#endif
    return s;
}

// A declaration is wanted when it is written in the parsed file, or in a non-system header that lives
// under one of the project roots (so umbrella headers and sibling headers contribute their types).
bool wanted(Ctx& cx, CXCursor c) {
    CXSourceLocation loc = A.clang_getCursorLocation(c);
    if (A.clang_Location_isFromMainFile(loc)) return true;
    if (cx.roots.empty() || A.clang_Location_isInSystemHeader(loc)) return false;
    CXFile file = nullptr; unsigned line = 0, col = 0, off = 0;
    A.clang_getSpellingLocation(loc, &file, &line, &col, &off);
    if (!file) return false;
    auto it = cx.fileOk.find(file);
    if (it != cx.fileOk.end()) return it->second;
    const std::string fp = normPath(str(A.clang_getFileName(file)));
    bool ok = false;
    for (const auto& r : cx.roots)
        if (fp.size() > r.size() && fp.compare(0, r.size(), r) == 0) { ok = true; break; }
    cx.fileOk[file] = ok;
    return ok;
}

void warnOnce(Ctx& cx, const std::string& msg) {
    if (cx.warned.insert(msg).second) cx.result->errors.push_back(msg);
}

CXType stripElaborated(CXType t) {
    for (int guard = 0; guard < 16 && (t.kind == CXType_Elaborated || t.kind == CXType_Attributed); ++guard)
        t = (t.kind == CXType_Elaborated) ? A.clang_Type_getNamedType(t) : A.clang_Type_getModifiedType(t);
    return t;
}

std::string recordOrEnumName(Ctx& cx, CXCursor decl, const std::string& typedefName) {
    auto it = cx.preferred.find(usr(decl));
    if (it != cx.preferred.end()) return it->second;
    const std::string n = spelling(decl);
    if (!isAnonName(n)) return n;
    return typedefName;   // may be empty
}

// =============================================================================
// CXType -> CType (types are resolved to plain C types, like CHeaderParser's resolveTypeNames)
//   typedefs -> underlying type      enums -> their integer type
//   function pointers -> void*       pointers to incomplete structs -> void*
// =============================================================================

void fill(Ctx& cx, CXType t, CType& ct, std::string& typedefName, int depth) {
    if (depth > 24) { ct.base = "void"; return; }

    switch (t.kind) {
    case CXType_Elaborated:  fill(cx, A.clang_Type_getNamedType(t), ct, typedefName, depth + 1); return;
    case CXType_Attributed:  fill(cx, A.clang_Type_getModifiedType(t), ct, typedefName, depth + 1); return;

    case CXType_Typedef: {
        CXCursor decl = A.clang_getTypeDeclaration(t);
        const std::string name = spelling(decl);
        if (isFixedWidthTypedef(name)) { ct.base = name; return; }
        CXType under = A.clang_getTypedefDeclUnderlyingType(decl);
        CXType u = stripElaborated(under);
        if (u.kind == CXType_Record || u.kind == CXType_Enum) {
            if (isAnonName(spelling(A.clang_getTypeDeclaration(u)))) typedefName = name;   // typedef struct {..} Foo;
        }
        fill(cx, under, ct, typedefName, depth + 1);
        return;
    }

    case CXType_Pointer: {
        ++ct.pointers;
        CXType pointee = A.clang_getPointeeType(t);
        const CXTypeKind ck = A.clang_getCanonicalType(pointee).kind;
        if (ck == CXType_FunctionProto || ck == CXType_FunctionNoProto) { ct.base = "void"; return; }
        fill(cx, pointee, ct, typedefName, depth + 1);
        return;
    }
    case CXType_LValueReference: ct.isRef     = true; fill(cx, A.clang_getPointeeType(t), ct, typedefName, depth + 1); return;
    case CXType_RValueReference: ct.isRvalRef = true; fill(cx, A.clang_getPointeeType(t), ct, typedefName, depth + 1); return;

    case CXType_ConstantArray:
    case CXType_IncompleteArray:
    case CXType_VariableArray:
    case CXType_DependentSizedArray: {
        const long long n = (t.kind == CXType_ConstantArray) ? A.clang_getArraySize(t) : -1;
        const bool innerWasArray = ct.isArray;
        const std::string innerSize = ct.arraySize;
        ct.isArray = false; ct.arraySize.clear();
        fill(cx, A.clang_getArrayElementType(t), ct, typedefName, depth + 1);
        // T[N][M] -> T[N*M]: OmniScript has no multi-dimensional arrays; the layout is identical.
        if (ct.isArray && n >= 0 && !ct.arraySize.empty()) {
            ct.arraySize = std::to_string(n * std::atoll(ct.arraySize.c_str()));
        } else {
            ct.isArray   = true;
            ct.arraySize = n >= 0 ? std::to_string(n) : "";
        }
        (void)innerWasArray; (void)innerSize;
        return;
    }

    case CXType_FunctionProto:
    case CXType_FunctionNoProto: ct.base = "void"; ++ct.pointers; return;

    case CXType_Record: {
        CXCursor decl = A.clang_getTypeDeclaration(t);
        if (A.clang_Type_getSizeOf(t) == CXTypeLayoutError_Incomplete) { ct.base = "void"; return; }   // opaque
        const std::string n = recordOrEnumName(cx, decl, typedefName);
        if (n.empty()) { warnOnce(cx, "unnamed struct/union type used by value; treated as void"); ct.base = "void"; return; }
        ct.base = n;
        return;
    }
    case CXType_Enum: {
        CXCursor decl = A.clang_getTypeDeclaration(t);
        fill(cx, A.clang_getEnumDeclIntegerType(decl), ct, typedefName, depth + 1);
        return;
    }

    case CXType_Void:       ct.base = "void";               return;
    case CXType_Bool:       ct.base = "bool";               return;
    case CXType_Char_U:
    case CXType_Char_S:     ct.base = "char";               return;
    case CXType_SChar:      ct.base = "signed char";        return;
    case CXType_UChar:      ct.base = "unsigned char";      return;
    case CXType_Short:      ct.base = "short";              return;
    case CXType_UShort:     ct.base = "unsigned short";     return;
    case CXType_Int:        ct.base = "int";                return;
    case CXType_UInt:       ct.base = "unsigned int";       return;
    case CXType_Long:
    case CXType_ULong: {
        // Width depends on the data model (LLP64 on Windows: 4 bytes, LP64 elsewhere: 8), so ask libclang.
        const bool uns = t.kind == CXType_ULong;
        const bool wide = A.clang_Type_getSizeOf(t) == 8;
        ct.base = wide ? (uns ? "unsigned long long" : "long long") : (uns ? "unsigned int" : "int");
        return;
    }
    case CXType_LongLong:   ct.base = "long long";          return;
    case CXType_ULongLong:  ct.base = "unsigned long long"; return;
    case CXType_Float:
    case CXType_Half:
    case CXType_Float16:    ct.base = "float";              return;
    case CXType_Double:     ct.base = "double";             return;
    case CXType_LongDouble:
    case CXType_Float128:   ct.base = "long double";        return;
    case CXType_WChar:      ct.base = "wchar_t";            return;
    case CXType_Char16:     ct.base = "char16_t";           return;
    case CXType_Char32:     ct.base = "char32_t";           return;
    case CXType_Int128:     ct.base = "__int128";          warnOnce(cx, "__int128 has no OmniScript equivalent"); return;
    case CXType_UInt128:    ct.base = "unsigned __int128"; warnOnce(cx, "unsigned __int128 has no OmniScript equivalent"); return;

    default: {
        CXType canon = A.clang_getCanonicalType(t);
        if (canon.kind != t.kind) { fill(cx, canon, ct, typedefName, depth + 1); return; }
        warnOnce(cx, "unsupported type '" + str(A.clang_getTypeSpelling(t)) + "' treated as void");
        ct.base = "void";
        return;
    }
    }
}

void convertType(Ctx& cx, CXType t, CType& out) {
    out = CType{};
    std::string typedefName;
    fill(cx, t, out, typedefName, 0);
    if (A.clang_isConstQualifiedType(t)) {
        if (out.pointers > 0) out.isConstPtr = true;   // char* const
        else                  out.qualifiers.push_back("const");
    }
}

// =============================================================================
// Constant evaluation
// =============================================================================

std::string evalToString(CXCursor c) {
    CXEvalResult r = A.clang_Cursor_Evaluate(c);
    if (!r) return {};
    std::string out;
    switch (A.clang_EvalResult_getKind(r)) {
    case CXEval_Int:
        out = A.clang_EvalResult_isUnsignedInt(r) ? std::to_string(A.clang_EvalResult_getAsUnsigned(r))
                                                  : std::to_string(A.clang_EvalResult_getAsLongLong(r));
        break;
    case CXEval_Float: {
        std::ostringstream ss; ss.precision(17); ss << A.clang_EvalResult_getAsDouble(r);
        out = ss.str();
        if (out.find_first_of(".eEn") == std::string::npos) out += ".0";
        break;
    }
    case CXEval_StrLiteral: {
        const char* s = A.clang_EvalResult_getAsStr(r);
        if (s) {
            out = "\"";
            for (const char* p = s; *p; ++p) {
                if (*p == '"' || *p == '\\') out += '\\';
                if (*p == '\n') { out += "\\n"; continue; }
                out += *p;
            }
            out += '"';
        }
        break;
    }
    default: break;
    }
    A.clang_EvalResult_dispose(r);
    return out;
}

// =============================================================================
// Declarations
// =============================================================================

struct Frame {
    Ctx*        cx;
    std::string ns;
    std::string owner;     // class/struct name for members
    Linkage     linkage;
};

CXChildVisitResult visitScope(CXCursor c, CXCursor, CXClientData d);

std::string typeKey(const std::vector<CParam>& ps) {
    std::string k;
    for (const auto& p : ps) { k += p.isVarArg ? "..." : p.type.toString(); k += ','; }
    return k;
}

void addFunction(Frame& f, CXCursor c, CXCursorKind kind) {
    Ctx& cx = *f.cx;
    CFunctionDecl fn;
    fn.ns = f.ns; fn.classOwner = f.owner; fn.linkage = f.linkage;
    fn.name = spelling(c);
    if (fn.name.empty()) return;

    if (kind == CXCursor_FunctionTemplate) {
        fn.isTemplate = true;
        if (cx.seenFn.insert(fn.qualifiedName() + "<T>").second) cx.result->functions.push_back(std::move(fn));
        return;
    }
    fn.isConstructor = kind == CXCursor_Constructor;
    fn.isDestructor  = kind == CXCursor_Destructor;
    fn.isOperator    = fn.name.rfind("operator", 0) == 0 && fn.name.size() > 8 && !std::isalnum((unsigned char)fn.name[8]) && fn.name[8] != '_';

    CXType ft = A.clang_getCursorType(c);
    convertType(cx, A.clang_getCursorResultType(c), fn.returnType);

    const int n = A.clang_Cursor_getNumArguments(c);
    for (int i = 0; i < n; ++i) {
        CXCursor arg = A.clang_Cursor_getArgument(c, static_cast<unsigned>(i));
        CParam p;
        p.name = spelling(arg);
        convertType(cx, A.clang_getCursorType(arg), p.type);
        fn.params.push_back(std::move(p));
    }
    fn.isVariadic = A.clang_isFunctionTypeVariadic(ft) != 0;
    fn.isStatic   = A.clang_Cursor_getStorageClass(c) == CX_SC_Static;
    fn.isInline   = A.clang_Cursor_isFunctionInlined(c) != 0;
    if (kind == CXCursor_CXXMethod) {
        fn.isStatic      = A.clang_CXXMethod_isStatic(c) != 0;
        fn.isVirtual     = A.clang_CXXMethod_isVirtual(c) != 0;
        fn.isPureVirtual = A.clang_CXXMethod_isPureVirtual(c) != 0;
        fn.isConst       = A.clang_CXXMethod_isConst(c) != 0;
    }
    const std::string key = fn.qualifiedName() + "(" + typeKey(fn.params) + ")";
    if (cx.seenFn.insert(key).second) cx.result->functions.push_back(std::move(fn));
}

void addVariable(Frame& f, CXCursor c) {
    Ctx& cx = *f.cx;
    CVarDecl v;
    v.ns = f.ns; v.classOwner = f.owner;
    v.name = spelling(c);
    if (v.name.empty()) return;
    CXType t = A.clang_getCursorType(c);
    convertType(cx, t, v.type);
    const CX_StorageClass sc = A.clang_Cursor_getStorageClass(c);
    v.isExtern = sc == CX_SC_Extern;
    v.isStatic = sc == CX_SC_Static || !f.owner.empty();
    v.isConst  = A.clang_isConstQualifiedType(t) != 0;
    if (v.isConst) v.defaultValue = evalToString(c);
    const std::string key = joinNs(joinNs(v.ns, v.classOwner), v.name);
    if (cx.seenVar.insert(key).second) cx.result->variables.push_back(std::move(v));
}

struct EnumFrame { Ctx* cx; CEnumDecl* decl; bool isUnsigned; };

CXChildVisitResult visitEnumerators(CXCursor c, CXCursor, CXClientData d) {
    auto& f = *static_cast<EnumFrame*>(d);
    if (A.clang_getCursorKind(c) == CXCursor_EnumConstantDecl) {
        const std::string v = f.isUnsigned ? std::to_string(A.clang_getEnumConstantDeclUnsignedValue(c))
                                           : std::to_string(A.clang_getEnumConstantDeclValue(c));
        f.decl->enumerators.emplace_back(spelling(c), v);
    }
    return CXChildVisit_Continue;
}

void addEnum(Frame& f, CXCursor c) {
    Ctx& cx = *f.cx;
    if (!A.clang_isCursorDefinition(c)) return;
    CEnumDecl e;
    e.ns = f.ns;
    e.name = recordOrEnumName(cx, c, "");
    e.isClass = A.clang_EnumDecl_isScoped(c) != 0;
    CXType it = A.clang_getEnumDeclIntegerType(c);
    CType u; convertType(cx, it, u);
    e.underlying = u.base;
    EnumFrame ef{&cx, &e, isUnsignedKind(A.clang_getCanonicalType(it).kind)};
    A.clang_visitChildren(c, visitEnumerators, &ef);
    if (cx.seenEnum.insert(usr(c)).second) cx.result->enums.push_back(std::move(e));
}

struct StructFrame { Frame* outer; CStructDecl* decl; };

CXChildVisitResult visitMembers(CXCursor c, CXCursor, CXClientData d) {
    auto& sf = *static_cast<StructFrame*>(d);
    Ctx& cx = *sf.outer->cx;
    switch (A.clang_getCursorKind(c)) {
    case CXCursor_FieldDecl: {
        CField fld;
        fld.name = spelling(c);
        CXType t = A.clang_getCursorType(c);
        convertType(cx, t, fld.type);
        fld.isConst = A.clang_isConstQualifiedType(t) != 0;
        if (A.clang_Cursor_isBitField(c)) { fld.isBitField = true; fld.bitWidth = A.clang_getFieldDeclBitWidth(c); }
        sf.decl->fields.push_back(std::move(fld));
        break;
    }
    case CXCursor_VarDecl: {   // static data member
        Frame mf{&cx, sf.outer->ns, sf.decl->name, sf.outer->linkage};
        addVariable(mf, c);
        break;
    }
    case CXCursor_CXXBaseSpecifier:
        sf.decl->bases.push_back(spelling(c));
        break;
    case CXCursor_CXXMethod: case CXCursor_Constructor: case CXCursor_Destructor:
    case CXCursor_FunctionTemplate: case CXCursor_ConversionFunction: {
        if (A.clang_getCXXAccessSpecifier(c) != CX_CXXPublic) break;
        Frame mf{&cx, sf.outer->ns, sf.decl->name, sf.outer->linkage};
        addFunction(mf, c, A.clang_getCursorKind(c));
        break;
    }
    default: break;
    }
    return CXChildVisit_Continue;
}

void addRecord(Frame& f, CXCursor c, CXCursorKind kind) {
    Ctx& cx = *f.cx;
    const bool def = A.clang_isCursorDefinition(c) != 0;
    if (!def) {   // forward declaration: only worth reporting when nothing defines it
        CXCursor d = A.clang_getCursorDefinition(c);
        if (!A.clang_Cursor_isNull(d)) return;
    }
    CStructDecl s;
    s.ns = f.ns;
    s.kind = kind == CXCursor_UnionDecl ? "union" : (kind == CXCursor_ClassDecl || kind == CXCursor_ClassTemplate ? "class" : "struct");
    s.name = recordOrEnumName(cx, c, "");
    s.isDefinition = def;
    s.isTemplate = kind == CXCursor_ClassTemplate;
    if (s.name.empty()) return;   // anonymous and never named: its members cannot be referenced
    if (!cx.seenStruct.insert(usr(c)).second) return;
    if (def && !s.isTemplate) {
        const CXType rt = A.clang_getCursorType(c);
        const bool invalid = A.invalidDecl && A.invalidDecl(c) != 0;   // e.g. a field type from a missing header
        const long long sz = invalid ? -1 : A.clang_Type_getSizeOf(rt), al = invalid ? -1 : A.clang_Type_getAlignOf(rt);
        if (sz >= 0 && al >= 0) { s.size = sz; s.align = al; }
        if (invalid) warnOnce(cx, "some structs have unresolved members (missing include?); their layout was not verified");
        StructFrame sf{&f, &s};
        A.clang_visitChildren(c, visitMembers, &sf);
    }
    cx.result->structs.push_back(std::move(s));
}

void addTypedef(Frame& f, CXCursor c, bool isUsing) {
    Ctx& cx = *f.cx;
    CTypedef td;
    td.ns = f.ns; td.alias = spelling(c); td.isUsing = isUsing;
    if (td.alias.empty()) return;
    convertType(cx, A.clang_getTypedefDeclUnderlyingType(c), td.underlyingType);
    if (cx.seenTypedef.insert(joinNs(td.ns, td.alias)).second) cx.result->typedefs.push_back(std::move(td));
}

// ---- #define constants -----------------------------------------------------

// ---- integer macro evaluation ------------------------------------------------------------------

std::uint64_t numMask(int bits) { return bits >= 64 ? ~0ULL : ((1ULL << bits) - 1); }
std::int64_t  numSigned(const Num& n) {
    std::uint64_t m = n.v & numMask(n.bits);
    if (!n.uns && n.bits < 64 && ((m >> (n.bits - 1)) & 1)) m |= ~numMask(n.bits);
    return static_cast<std::int64_t>(m);
}
Num numConvert(const Num& n, int bits, bool uns) {
    Num r; r.bits = bits; r.uns = uns;
    r.v = (n.uns ? (n.v & numMask(n.bits)) : static_cast<std::uint64_t>(numSigned(n))) & numMask(bits);
    return r;
}
Num numPromote(const Num& n) { return n.bits < 32 ? numConvert(n, 32, false) : n; }

bool parseIntToken(const std::string& tok, Num& out) {
    if (tok.empty() || !std::isdigit(static_cast<unsigned char>(tok[0]))) return false;
    std::string d = tok; bool u = false; int l = 0;
    while (!d.empty()) {
        const char c = d.back();
        if (c == 'u' || c == 'U') { u = true; d.pop_back(); }
        else if (c == 'l' || c == 'L') { ++l; d.pop_back(); }
        else break;
    }
    const bool hex = d.size() > 1 && d[0] == '0' && (d[1] == 'x' || d[1] == 'X');
    const bool bin = d.size() > 1 && d[0] == '0' && (d[1] == 'b' || d[1] == 'B');
    const bool oct = !hex && !bin && d.size() > 1 && d[0] == '0';
    if (!hex && !bin && d.find_first_not_of("0123456789") != std::string::npos) return false;   // float / exponent
    char* end = nullptr; errno = 0;
    const unsigned long long v = std::strtoull(bin ? d.c_str() + 2 : d.c_str(), &end, bin ? 2 : hex ? 16 : oct ? 8 : 10);
    if (!end || *end != '\0' || errno) return false;
    const bool decimal = !hex && !oct && !bin;
    Num n; n.v = v;
    if (l == 0 && !u && v <= 0x7FFFFFFFULL)                      { n.bits = 32; n.uns = false; }
    else if (l == 0 && (u || !decimal) && v <= 0xFFFFFFFFULL)    { n.bits = 32; n.uns = true; }
    else if (!u && v <= 0x7FFFFFFFFFFFFFFFULL)                   { n.bits = 64; n.uns = false; }
    else if (u || !decimal)                                      { n.bits = 64; n.uns = true; }
    else return false;
    out = n;
    return true;
}

struct MacroEval {
    using Toks = std::vector<std::pair<std::string, CXTokenKind>>;
    const Toks& t; const Ctx& cx; std::size_t i = 0;

    bool is(const char* p) const { return i < t.size() && t[i].second == CXToken_Punctuation && t[i].first == p; }

    static bool common(const Num& a0, const Num& b0, Num& a, Num& b) {
        const Num pa = numPromote(a0), pb = numPromote(b0);
        const int bits = std::max(pa.bits, pb.bits);
        const bool uns = (pa.bits == bits && pa.uns) || (pb.bits == bits && pb.uns);
        a = numConvert(pa, bits, uns); b = numConvert(pb, bits, uns);
        return true;
    }
    bool primary(Num& out) {
        if (i >= t.size()) return false;
        const auto& [tok, kind] = t[i];
        if (kind == CXToken_Literal) { ++i; return parseIntToken(tok, out); }
        if (kind == CXToken_Identifier) {
            auto it = cx.macroNums.find(tok);
            if (it == cx.macroNums.end()) return false;
            ++i; out = it->second; return true;
        }
        if (is("(")) {
            ++i;
            if (!orExpr(out) || !is(")")) return false;
            ++i; return true;
        }
        return false;
    }
    bool unary(Num& out) {
        if (is("-") || is("+") || is("~")) {
            const char op = t[i].first[0]; ++i;
            Num v; if (!unary(v)) return false;
            v = numPromote(v);
            if (op == '-') v.v = (0 - v.v) & numMask(v.bits);
            else if (op == '~') v.v = (~v.v) & numMask(v.bits);
            out = v; return true;
        }
        return primary(out);
    }
    bool mul(Num& out) {
        if (!unary(out)) return false;
        while (is("*") || is("/") || is("%")) {
            const char op = t[i].first[0]; ++i;
            Num r, a, b; if (!unary(r)) return false;
            common(out, r, a, b);
            if (op == '*') a.v = (a.v * b.v) & numMask(a.bits);
            else {
                if ((b.v & numMask(b.bits)) == 0) return false;
                if (a.uns) a.v = op == '/' ? (a.v / b.v) : (a.v % b.v);
                else {
                    const std::int64_t x = numSigned(a), y = numSigned(b);
                    if (y == -1) { if (op == '%') a.v = 0; else a.v = (0 - a.v) & numMask(a.bits); }
                    else a.v = static_cast<std::uint64_t>(op == '/' ? x / y : x % y) & numMask(a.bits);
                }
            }
            out = a;
        }
        return true;
    }
    bool add(Num& out) {
        if (!mul(out)) return false;
        while (is("+") || is("-")) {
            const char op = t[i].first[0]; ++i;
            Num r, a, b; if (!mul(r)) return false;
            common(out, r, a, b);
            a.v = (op == '+' ? a.v + b.v : a.v - b.v) & numMask(a.bits);
            out = a;
        }
        return true;
    }
    bool shift(Num& out) {
        if (!add(out)) return false;
        while (is("<<") || is(">>")) {
            const bool left = t[i].first == "<<"; ++i;
            Num r; if (!add(r)) return false;
            Num a = numPromote(out);
            const std::int64_t cnt = numSigned(numPromote(r));
            if (cnt < 0 || cnt >= a.bits) return false;
            if (left) a.v = (a.v << cnt) & numMask(a.bits);
            else if (a.uns) a.v = (a.v & numMask(a.bits)) >> cnt;
            else a.v = static_cast<std::uint64_t>(numSigned(a) >> cnt) & numMask(a.bits);
            out = a;
        }
        return true;
    }
    bool andExpr(Num& out) {
        if (!shift(out)) return false;
        while (is("&")) { ++i; Num r, a, b; if (!shift(r)) return false; common(out, r, a, b); a.v &= b.v; out = a; }
        return true;
    }
    bool xorExpr(Num& out) {
        if (!andExpr(out)) return false;
        while (is("^")) { ++i; Num r, a, b; if (!andExpr(r)) return false; common(out, r, a, b); a.v ^= b.v; out = a; }
        return true;
    }
    bool orExpr(Num& out) {
        if (!xorExpr(out)) return false;
        while (is("|")) { ++i; Num r, a, b; if (!xorExpr(r)) return false; common(out, r, a, b); a.v |= b.v; out = a; }
        return true;
    }
};

bool evalMacroInt(const Ctx& cx, const MacroEval::Toks& t, Num& out) {
    MacroEval e{t, cx};
    Num v;
    if (!e.orExpr(v) || e.i != t.size()) return false;
    out = v;
    return true;
}

std::string numText(const Num& n) {
    char buf[40];
    if (!n.uns) std::snprintf(buf, sizeof buf, "%lld", static_cast<long long>(numSigned(n)));
    else {
        const std::uint64_t v = n.v & numMask(n.bits);
        if (v < 0x80000000ULL) std::snprintf(buf, sizeof buf, "%llu", static_cast<unsigned long long>(v));
        else                   std::snprintf(buf, sizeof buf, "0x%llX", static_cast<unsigned long long>(v));
    }
    return buf;
}


void addMacro(Ctx& cx, CXCursor c) {
    if (A.clang_Cursor_isMacroFunctionLike(c) || A.clang_Cursor_isMacroBuiltin(c)) return;
    const std::string name = spelling(c);
    if (name.empty()) return;

    CXToken* toks = nullptr; unsigned n = 0;
    A.clang_tokenize(cx.tu, A.clang_getCursorExtent(c), &toks, &n);
    if (!toks) return;
    std::vector<std::pair<std::string, CXTokenKind>> t;
    for (unsigned i = 1; i < n; ++i)   // token 0 is the macro name
        t.emplace_back(str(A.clang_getTokenSpelling(cx.tu, toks[i])), A.clang_getTokenKind(toks[i]));
    A.clang_disposeTokens(cx.tu, toks, n);
    if (t.empty()) return;

    CVarDecl cv;
    cv.name = name; cv.isConst = true;

    if (t.size() == 1 && t[0].first.size() >= 2 && t[0].first.front() == '"' && t[0].first.back() == '"') {
        cv.type.base = "char"; cv.type.pointers = 1; cv.defaultValue = t[0].first;
    } else if (Num val; evalMacroInt(cx, t, val)) {
        cv.type.base = val.bits == 64 ? "long long" : "int";
        if (val.uns) cv.type.qualifiers.push_back("unsigned");
        cv.defaultValue = numText(val);
        cx.macroNums[name] = val;
    } else {
        std::string expr; bool sawNumber = false, isFloat = false, isLong = false;
        for (const auto& [tok, kind] : t) {
            if (kind == CXToken_Literal) {
                if (!std::isdigit((unsigned char)tok[0]) && tok[0] != '.') return;     // char / string literal in an expression
                const bool hex = tok.size() > 1 && tok[0] == '0' && (tok[1] == 'x' || tok[1] == 'X');
                if (!hex && tok.find_first_of(".eE") != std::string::npos) isFloat = true;
                if (hex && tok.size() > 10) isLong = true;
                if (tok.find_first_of("lL") != std::string::npos) isLong = true;
                sawNumber = true; expr += tok;
            } else if (kind == CXToken_Punctuation) {
                if (tok.size() > 2 || !std::strchr("+-*/%()<>|&^~", tok[0]) ) { if (tok != "<<" && tok != ">>") return; }
                expr += tok;
            } else if (kind == CXToken_Identifier) {
                auto it = cx.macros.find(tok);                     // refers to an earlier constant: inline it
                if (it == cx.macros.end() || it->second.first.empty() || it->second.first[0] == '"') return;
                sawNumber = true;
                if (it->second.second == "double") isFloat = true;
                if (it->second.second == "long long") isLong = true;
                expr += "(" + it->second.first + ")";
            } else return;
            expr += ' ';
        }
        if (!sawNumber) return;
        cv.type.base = isFloat ? "double" : (isLong ? "long long" : "int");
        cv.defaultValue = expr;
    }
    cx.macros[name] = {cv.defaultValue, cv.type.base == "char" ? std::string("char") : cv.type.base};
    for (auto& e : cx.result->constants) if (e.name == name) { e = cv; return; }
    cx.result->constants.push_back(std::move(cv));
}

// ---- scope walk --------------------------------------------------------------

void handleDecl(Frame& f, CXCursor c) {
    Ctx& cx = *f.cx;
    const CXCursorKind k = A.clang_getCursorKind(c);
    if (!wanted(cx, c)) return;

    switch (k) {
    case CXCursor_Namespace: {
        Frame nf{f.cx, joinNs(f.ns, spelling(c)), f.owner, Linkage::Cpp};
        A.clang_visitChildren(c, visitScope, &nf);
        return;
    }
    case CXCursor_LinkageSpec:
    case CXCursor_UnexposedDecl: {
        Frame nf{f.cx, f.ns, f.owner, k == CXCursor_LinkageSpec ? Linkage::C : f.linkage};
        A.clang_visitChildren(c, visitScope, &nf);
        return;
    }
    default: break;
    }

    if (cx.pass1) {   // pass 1 only learns typedef names for anonymous / '_'-prefixed structs and enums
        if (k == CXCursor_TypedefDecl) {
            CXType u = stripElaborated(A.clang_getTypedefDeclUnderlyingType(c));
            if (u.kind == CXType_Record || u.kind == CXType_Enum) {
                CXCursor decl = A.clang_getTypeDeclaration(u);
                const std::string n = spelling(decl);
                if (isAnonName(n) || n[0] == '_') cx.preferred[usr(decl)] = spelling(c);
            }
        }
        return;
    }

    switch (k) {
    case CXCursor_FunctionDecl:
    case CXCursor_FunctionTemplate:  addFunction(f, c, k); break;
    case CXCursor_VarDecl:           addVariable(f, c); break;
    case CXCursor_EnumDecl:          addEnum(f, c); break;
    case CXCursor_StructDecl:
    case CXCursor_UnionDecl:
    case CXCursor_ClassDecl:
    case CXCursor_ClassTemplate:     addRecord(f, c, k); break;
    case CXCursor_TypedefDecl:       addTypedef(f, c, false); break;
    case CXCursor_TypeAliasDecl:     addTypedef(f, c, true); break;
    case CXCursor_MacroDefinition:   addMacro(cx, c); break;
    default: break;
    }
}

CXChildVisitResult visitScope(CXCursor c, CXCursor, CXClientData d) {
    handleDecl(*static_cast<Frame*>(d), c);
    return CXChildVisit_Continue;
}

// =============================================================================
// Command line
// =============================================================================

// Where clang's own headers (stddef.h, stdarg.h, ...) and the C library headers live. libclang looks for
// them relative to libclang.dll, which only works inside a full LLVM install; so find them and say so.
void addSystemArgs(std::vector<std::string>& args, const ClangHeaderParser::Options& o) {
    std::error_code ec;
    std::vector<fs::path> roots;
    if (!o.toolchainDir.empty()) roots.emplace_back(o.toolchainDir);
    if (const char* e = std::getenv("OMNISCRIPT_TOOLCHAIN")) roots.emplace_back(e);
    const fs::path dir = exeDir();
    if (!dir.empty()) roots.push_back(dir / "toolchain");
    roots.push_back(fs::current_path(ec) / "dependencies" / "toolchain" / "llvm-mingw");
#ifdef _WIN32
    if (!dir.empty()) roots.push_back(dir / "dependencies" / "llvm");           // lib/clang/<ver>/include copied next to the exe
    roots.push_back(fs::current_path(ec) / "dependencies" / "llvm");
    roots.push_back(std::getenv("MSYS2_ROOT") ? fs::path(std::getenv("MSYS2_ROOT")) : fs::path("C:/msys64/ucrt64"));
#endif
    for (const auto& root : roots) {
        fs::path clangLib = root / "lib" / "clang";
        if (!fs::is_directory(clangLib, ec)) continue;
        fs::path best;
        for (const auto& v : fs::directory_iterator(clangLib, ec))
            if (fs::is_directory(v.path() / "include", ec) && (best.empty() || v.path() > best)) best = v.path();
        if (best.empty()) continue;
        args.push_back("-resource-dir=" + best.string());
        for (const fs::path& inc : {root / "x86_64-w64-mingw32" / "include", root / "include"})
            if (fs::is_directory(inc, ec)) { args.push_back("-isystem"); args.push_back(inc.string()); }
        return;
    }
}

} // namespace

// =============================================================================
// Public API
// =============================================================================

bool        ClangHeaderParser::available()         { return api().ok; }
std::string ClangHeaderParser::unavailableReason() { return api().ok ? std::string() : api().error; }

bool ClangHeaderParser::parse(CHeaderResult& out) {
    if (!api().ok) return false;
    m_included.clear();

    const fs::path p(m_path);
    std::string ext = p.extension().string();
    std::transform(ext.begin(), ext.end(), ext.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    const bool cppByName = ext == ".hpp" || ext == ".hh" || ext == ".hxx" || ext == ".h++" || ext == ".cpp" || ext == ".cc" || ext == ".cxx";

    const bool cppHeader = m_opts.forceCpp || cppByName;
    auto run = [&](bool cpp, CHeaderResult& res, int& errorCount, bool& built) -> void {
        std::vector<std::string> args = {"-x", cpp ? "c++" : "c", cpp ? "-std=c++17" : "-std=gnu11", "-Wno-everything",
                                         "-fno-delayed-template-parsing", "-fparse-all-comments"};
        args.pop_back();   // comments are not needed
        args.push_back("-I" + p.parent_path().string());
        {   // include root: <root>/<lib>/x.h may include "<lib>/y.h" or "<other>/z.h" (Vulkan: vulkan/ and vk_video/)
            std::error_code ec;
            const fs::path up = fs::absolute(p, ec).parent_path().parent_path();
            if (!ec && !up.empty() && up != up.root_path()) args.push_back("-I" + up.string());
        }
        for (const auto& d : m_opts.includeDirs) args.push_back("-I" + d);
        for (const auto& d : m_opts.defines)     args.push_back("-D" + d.first + (d.second.empty() ? "" : "=" + d.second));
        addSystemArgs(args, m_opts);
        for (const auto& a : m_opts.extraArgs)   args.push_back(a);
        if (const char* env = std::getenv("OMNISCRIPT_CLANG_ARGS")) {     // e.g. "-isystem C:/sdk/include -DFOO=1"
            std::istringstream ss(env); std::string a;
            while (ss >> a) args.push_back(a);
        }
        std::vector<const char*> argv;
        for (const auto& a : args) argv.push_back(a.c_str());
        if (std::getenv("OMNISCRIPT_CLANG_DEBUG")) {   // shows exactly what clang is given
            std::string line;
            for (const auto& a : args) line += a + " ";
            std::fprintf(stderr, "[libclang] %s%s\n", line.c_str(), m_path.c_str());
        }

        CXIndex idx = A.clang_createIndex(0, 0);
        CXTranslationUnit tu = nullptr;
        const unsigned flags = CXTranslationUnit_DetailedPreprocessingRecord | CXTranslationUnit_SkipFunctionBodies |
                               CXTranslationUnit_KeepGoing;
        const CXErrorCode ec = A.clang_parseTranslationUnit2(idx, m_path.c_str(), argv.data(), static_cast<int>(argv.size()),
                                                             nullptr, 0, flags, &tu);
        if (ec != CXError_Success || !tu) {
            res.errors.push_back("libclang could not parse '" + m_path + "' (error " + std::to_string(static_cast<int>(ec)) + ")");
            A.clang_disposeIndex(idx);
            built = false;
            return;
        }
        built = true;

        const unsigned nd = A.clang_getNumDiagnostics(tu);
        int shown = 0;
        for (unsigned i = 0; i < nd; ++i) {
            CXDiagnostic dg = A.clang_getDiagnostic(tu, i);
            if (A.clang_getDiagnosticSeverity(dg) >= CXDiagnostic_Error) {
                ++errorCount;
                if (shown++ < 8) res.errors.push_back(str(A.clang_formatDiagnostic(dg, A.clang_defaultDiagnosticDisplayOptions())));
            }
            A.clang_disposeDiagnostic(dg);
        }

        res.strictLinkage = true;
        Ctx cx;
        cx.result = &res; cx.tu = tu;
        if (m_opts.followProjectIncludes) {
            auto addRoot = [&](const fs::path& r) {
                std::string n = normPath(r);
                if (n.empty()) return;
                if (n.back() != '/') n += '/';
                cx.roots.push_back(std::move(n));
            };
            addRoot(p.parent_path());
            {
                std::error_code ec;
                const fs::path up = fs::absolute(p, ec).parent_path().parent_path();
                if (!ec && !up.empty() && up != up.root_path()) addRoot(up);
            }
            for (const auto& r : m_opts.ownedRoots) addRoot(r);
        }
        // A '.h' header re-parsed as C++ is still a C-style header: only real C++ files get C++ linkage
        // at file scope (namespaces switch to C++ linkage, extern "C" blocks back to C).
        Frame top{&cx, "", "", cppHeader ? Linkage::Cpp : Linkage::C};
        CXCursor root = A.clang_getTranslationUnitCursor(tu);
        cx.pass1 = true;  A.clang_visitChildren(root, visitScope, &top);
        cx.pass1 = false; A.clang_visitChildren(root, visitScope, &top);

        A.clang_getInclusions(tu, [](CXFile f, CXSourceLocation*, unsigned, CXClientData d) {
            static_cast<std::vector<std::string>*>(d)->push_back(str(A.clang_getFileName(f)));
        }, &m_included);

        A.clang_disposeTranslationUnit(tu);
        A.clang_disposeIndex(idx);
    };

    CHeaderResult first; first.filePath = m_path;
    int firstErrors = 0; bool built = false;
    run(m_opts.forceCpp || cppByName, first, firstErrors, built);

    // A '.h' header written in C++ fails as C: retry as C++ and keep whichever had fewer errors.
    if (built && firstErrors > 0 && !(m_opts.forceCpp || cppByName)) {
        CHeaderResult second; second.filePath = m_path;
        int secondErrors = 0; bool built2 = false;
        std::vector<std::string> keep = m_included;
        run(true, second, secondErrors, built2);
        if (built2 && secondErrors < firstErrors) { first = std::move(second); }
        else m_included = std::move(keep);
    }
    if (!built) { out.errors = std::move(first.errors); return false; }
    out = std::move(first);
    return true;
}

#endif // OS_HAVE_CLANG_C

} // namespace extern_support
} // namespace Omniscript