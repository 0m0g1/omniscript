// src/Modules/PackageManifest.cpp
#include <omniscript/Modules/PackageManifest.h>
#include <omniscript/Driver/BuildCache.h>

#include <cctype>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

namespace Omniscript {

namespace fs = std::filesystem;

namespace {

// ---------------------------------------------------------------------------
// Minimal JSONC reader: JSON plus // and /* */ comments and trailing commas.
// Object keys must still be quoted. A leading UTF-8 BOM is skipped.
// ---------------------------------------------------------------------------
struct Json {
    enum class Type { Null, Bool, Number, String, Array, Object };
    Type type = Type::Null;
    bool boolean = false;
    std::string text;                 // String value, or the literal text of a Number
    std::vector<Json> items;          // Array elements, or Object values
    std::vector<std::string> keys;    // Object keys, parallel to `items`

    // Last duplicate wins, like most JSON readers.
    const Json* find(const std::string& key) const {
        if (type != Type::Object) return nullptr;
        for (size_t i = keys.size(); i-- > 0;)
            if (keys[i] == key) return &items[i];
        return nullptr;
    }
};

class JsoncParser {
public:
    explicit JsoncParser(const std::string& s) : s_(s) {}

    bool parse(Json& out, std::string& error) {
        if (s_.compare(0, 3, "\xEF\xBB\xBF") == 0) pos_ = 3;
        if (!skip() || !value(out, 0)) { error = err_; return false; }
        if (!skip()) { error = err_; return false; }
        if (pos_ != s_.size()) { fail("unexpected content after the top-level value"); error = err_; return false; }
        return true;
    }

private:
    const std::string& s_;
    size_t pos_ = 0;
    std::string err_;

    bool fail(const std::string& msg) {
        size_t line = 1, col = 1;
        for (size_t i = 0; i < pos_ && i < s_.size(); ++i) {
            if (s_[i] == '\n') { ++line; col = 1; } else { ++col; }
        }
        err_ = "line " + std::to_string(line) + ", column " + std::to_string(col) + ": " + msg;
        return false;
    }

    bool atEnd() const { return pos_ >= s_.size(); }
    char peek() const { return s_[pos_]; }

    // Skips whitespace and comments. False only for an unterminated block comment.
    bool skip() {
        for (;;) {
            while (!atEnd() && (peek() == ' ' || peek() == '\t' || peek() == '\r' || peek() == '\n')) ++pos_;
            if (pos_ + 1 < s_.size() && s_[pos_] == '/' && s_[pos_ + 1] == '/') {
                while (!atEnd() && peek() != '\n') ++pos_;
            } else if (pos_ + 1 < s_.size() && s_[pos_] == '/' && s_[pos_ + 1] == '*') {
                const size_t start = pos_;
                const size_t close = s_.find("*/", pos_ + 2);
                if (close == std::string::npos) { pos_ = start; return fail("unterminated /* comment"); }
                pos_ = close + 2;
            } else {
                return true;
            }
        }
    }

    bool literal(const char* word, Json& out, Json::Type type, bool b) {
        const std::string w(word);
        if (s_.compare(pos_, w.size(), w) != 0) return fail("invalid value");
        pos_ += w.size();
        out.type = type;
        out.boolean = b;
        return true;
    }

    static void appendUtf8(std::string& out, uint32_t cp) {
        if (cp < 0x80) {
            out += static_cast<char>(cp);
        } else if (cp < 0x800) {
            out += static_cast<char>(0xC0 | (cp >> 6));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        } else if (cp < 0x10000) {
            out += static_cast<char>(0xE0 | (cp >> 12));
            out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        } else {
            out += static_cast<char>(0xF0 | (cp >> 18));
            out += static_cast<char>(0x80 | ((cp >> 12) & 0x3F));
            out += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
            out += static_cast<char>(0x80 | (cp & 0x3F));
        }
    }

    bool hex4(uint32_t& cp) {
        if (pos_ + 4 > s_.size()) return fail("incomplete \\u escape");
        cp = 0;
        for (int i = 0; i < 4; ++i) {
            const char c = s_[pos_ + i];
            cp <<= 4;
            if (c >= '0' && c <= '9') cp |= static_cast<uint32_t>(c - '0');
            else if (c >= 'a' && c <= 'f') cp |= static_cast<uint32_t>(c - 'a' + 10);
            else if (c >= 'A' && c <= 'F') cp |= static_cast<uint32_t>(c - 'A' + 10);
            else return fail("invalid \\u escape");
        }
        pos_ += 4;
        return true;
    }

    bool string(std::string& out) {
        ++pos_;   // opening quote
        out.clear();
        for (;;) {
            if (atEnd()) return fail("unterminated string");
            const char c = s_[pos_++];
            if (c == '"') return true;
            if (static_cast<unsigned char>(c) < 0x20) { --pos_; return fail("control character in string"); }
            if (c != '\\') { out += c; continue; }
            if (atEnd()) return fail("unterminated string");
            const char e = s_[pos_++];
            switch (e) {
                case '"': out += '"'; break;
                case '\\': out += '\\'; break;
                case '/': out += '/'; break;
                case 'b': out += '\b'; break;
                case 'f': out += '\f'; break;
                case 'n': out += '\n'; break;
                case 'r': out += '\r'; break;
                case 't': out += '\t'; break;
                case 'u': {
                    uint32_t cp = 0;
                    if (!hex4(cp)) return false;
                    if (cp >= 0xD800 && cp <= 0xDBFF) {   // high surrogate: needs a low one
                        uint32_t lo = 0;
                        if (s_.compare(pos_, 2, "\\u") != 0) return fail("unpaired surrogate in \\u escape");
                        pos_ += 2;
                        if (!hex4(lo)) return false;
                        if (lo < 0xDC00 || lo > 0xDFFF) return fail("unpaired surrogate in \\u escape");
                        cp = 0x10000 + ((cp - 0xD800) << 10) + (lo - 0xDC00);
                    } else if (cp >= 0xDC00 && cp <= 0xDFFF) {
                        return fail("unpaired surrogate in \\u escape");
                    }
                    appendUtf8(out, cp);
                    break;
                }
                default: --pos_; return fail("invalid escape sequence");
            }
        }
    }

    bool number(Json& out) {
        const size_t start = pos_;
        if (peek() == '-') ++pos_;
        bool digits = false;
        while (!atEnd() && (std::isdigit(static_cast<unsigned char>(peek())) || peek() == '.' ||
                            peek() == 'e' || peek() == 'E' || peek() == '+' || peek() == '-')) {
            if (std::isdigit(static_cast<unsigned char>(peek()))) digits = true;
            ++pos_;
        }
        if (!digits) { pos_ = start; return fail("invalid number"); }
        out.type = Json::Type::Number;
        out.text = s_.substr(start, pos_ - start);
        char* end = nullptr;
        std::strtod(out.text.c_str(), &end);
        if (!end || *end != '\0') { pos_ = start; return fail("invalid number"); }
        return true;
    }

    bool value(Json& out, int depth) {
        if (depth > 128) return fail("nesting is too deep");
        if (atEnd()) return fail("unexpected end of file");
        const char c = peek();
        if (c == '{') return object(out, depth);
        if (c == '[') return array(out, depth);
        if (c == '"') { out.type = Json::Type::String; return string(out.text); }
        if (c == 't') return literal("true", out, Json::Type::Bool, true);
        if (c == 'f') return literal("false", out, Json::Type::Bool, false);
        if (c == 'n') return literal("null", out, Json::Type::Null, false);
        if (c == '-' || std::isdigit(static_cast<unsigned char>(c))) return number(out);
        return fail(std::string("unexpected character '") + c + "'");
    }

    bool object(Json& out, int depth) {
        out.type = Json::Type::Object;
        ++pos_;
        for (;;) {
            if (!skip()) return false;
            if (atEnd()) return fail("unterminated object");
            if (peek() == '}') { ++pos_; return true; }   // also accepts a trailing comma
            if (peek() != '"') return fail("expected a quoted property name");
            std::string key;
            if (!string(key)) return false;
            if (!skip()) return false;
            if (atEnd() || peek() != ':') return fail("expected ':' after property name");
            ++pos_;
            if (!skip()) return false;
            Json v;
            if (!value(v, depth + 1)) return false;
            out.keys.push_back(std::move(key));
            out.items.push_back(std::move(v));
            if (!skip()) return false;
            if (atEnd()) return fail("unterminated object");
            if (peek() == ',') { ++pos_; continue; }
            if (peek() == '}') { ++pos_; return true; }
            return fail("expected ',' or '}'");
        }
    }

    bool array(Json& out, int depth) {
        out.type = Json::Type::Array;
        ++pos_;
        for (;;) {
            if (!skip()) return false;
            if (atEnd()) return fail("unterminated array");
            if (peek() == ']') { ++pos_; return true; }
            Json v;
            if (!value(v, depth + 1)) return false;
            out.items.push_back(std::move(v));
            if (!skip()) return false;
            if (atEnd()) return fail("unterminated array");
            if (peek() == ',') { ++pos_; continue; }
            if (peek() == ']') { ++pos_; return true; }
            return fail("expected ',' or ']'");
        }
    }
};

// ---------------------------------------------------------------------------
// omni.json -> PackageManifest
// ---------------------------------------------------------------------------
bool fieldString(const Json& obj, const char* key, std::string& out, const std::string& where, std::string& error) {
    const Json* f = obj.find(key);
    if (!f) return true;
    if (f->type == Json::Type::String || f->type == Json::Type::Number) { out = f->text; return true; }
    error = where + ": '" + key + "' must be a string";
    return false;
}

bool parseDependencies(const Json* node, const char* section, std::map<std::string, Dependency>& out,
                       const std::string& file, std::string& error) {
    if (!node) return true;
    if (node->type != Json::Type::Object) {
        error = file + ": '" + section + "' must be an object";
        return false;
    }
    for (size_t i = 0; i < node->keys.size(); ++i) {
        const std::string& alias = node->keys[i];
        const Json& v = node->items[i];
        const std::string where = file + ": " + section + "." + alias;

        // The import resolver splits "alias.module.path" at the first dot.
        if (alias.empty() || alias.find('.') != std::string::npos) {
            error = where + ": a dependency alias must be non-empty and contain no '.'";
            return false;
        }

        Dependency dep;
        dep.alias = alias;
        dep.package = alias;

        if (v.type == Json::Type::String) {
            dep.version = v.text;                       // "json2": "^2"
        } else if (v.type == Json::Type::Object) {
            std::string package, path, url, git;
            if (!fieldString(v, "package", package, where, error) ||
                !fieldString(v, "version", dep.version, where, error) ||
                !fieldString(v, "path", path, where, error) ||
                !fieldString(v, "url", url, where, error) ||
                !fieldString(v, "git", git, where, error) ||
                !fieldString(v, "integrity", dep.integrity, where, error)) return false;
            if (!package.empty()) dep.package = package;
            const int sources = (!path.empty()) + (!url.empty()) + (!git.empty());
            if (sources > 1) {
                error = where + ": specify only one of 'path', 'url' or 'git'";
                return false;
            }
            if (!path.empty()) { dep.kind = Dependency::Kind::Path; dep.location = path; }
            else if (!url.empty()) { dep.kind = Dependency::Kind::Url; dep.location = url; }
            else if (!git.empty()) { dep.kind = Dependency::Kind::Git; dep.location = git; }
            if (dep.kind == Dependency::Kind::Url && dep.integrity.empty()) {
                error = where + ": a 'url' dependency requires an 'integrity' (sha256-...) value";
                return false;
            }
        } else {
            error = where + ": must be a version string or an object";
            return false;
        }
        out[alias] = std::move(dep);
    }
    return true;
}

std::optional<PackageManifest> readManifestFile(const fs::path& file, std::string& error) {
    std::ifstream in(file, std::ios::binary);
    if (!in) {
        error = file.generic_string() + ": could not be opened";
        return std::nullopt;
    }
    std::ostringstream buf;
    buf << in.rdbuf();
    const std::string text = buf.str();

    Json root;
    std::string parseError;
    if (!JsoncParser(text).parse(root, parseError)) {
        error = file.generic_string() + ": " + parseError;
        return std::nullopt;
    }
    const std::string name = file.generic_string();
    if (root.type != Json::Type::Object) {
        error = name + ": the top level must be an object";
        return std::nullopt;
    }

    PackageManifest m;
    if (!fieldString(root, "name", m.name, name, error) ||
        !fieldString(root, "version", m.version, name, error) ||
        !fieldString(root, "edition", m.edition, name, error) ||
        !fieldString(root, "main", m.main, name, error)) return std::nullopt;
    if (m.name.empty()) {
        error = name + ": missing required 'name'";
        return std::nullopt;
    }
    if (m.edition.empty()) m.edition = "1";
    if (m.main.empty()) m.main = "src/main.os";

    if (!parseDependencies(root.find("dependencies"), "dependencies", m.dependencies, name, error) ||
        !parseDependencies(root.find("devDependencies"), "devDependencies", m.devDependencies, name, error))
        return std::nullopt;

    std::error_code ec;
    fs::path abs = fs::absolute(file, ec);
    if (ec) abs = file;
    m.root = abs.parent_path().string();
    return m;
}

class JsonManifestReader : public ManifestReader {
public:
    bool canRead(const std::string& filename) const override {
        return fs::path(filename).filename() == "omni.json";
    }
    std::optional<PackageManifest> read(const std::string& path, std::string& error) override {
        return readManifestFile(fs::path(path), error);
    }
};

} // namespace

// nullopt with an empty `error`  => no omni.json above startDir (single-file script mode).
// nullopt with a non-empty `error` => one was found but could not be read; callers should report it.
std::optional<PackageManifest> findManifest(const std::string& startDir, std::string& error) {
    error.clear();
    std::error_code ec;

    fs::path dir = startDir.empty() ? fs::current_path(ec) : fs::path(startDir);
    dir = fs::absolute(dir, ec).lexically_normal();
    if (fs::is_regular_file(dir, ec)) dir = dir.parent_path();          // startDir may be the entry file
    if (dir.filename().empty() && dir.has_relative_path()) dir = dir.parent_path();   // trailing slash

    JsonManifestReader reader;
    for (;;) {
        const fs::path candidate = dir / "omni.json";
        if (reader.canRead(candidate.string()) && fs::is_regular_file(candidate, ec)) {
            // A cached build must be rebuilt when omni.json changes (e.g. a dependency re-pointed).
            BuildCache::global().record(candidate.string());
            return reader.read(candidate.string(), error);
        }
        BuildCache::global().recordMissing(candidate.string());   // a nearer omni.json appearing also invalidates
        const fs::path parent = dir.parent_path();
        if (parent.empty() || parent == dir) break;   // reached the root
        dir = parent;
    }
    return std::nullopt;
}

std::optional<PackageManifest> readManifestInDir(const std::string& dir, std::string& error) {
    error.clear();
    std::error_code ec;
    const fs::path file = fs::absolute(fs::path(dir), ec).lexically_normal() / "omni.json";
    if (!fs::is_regular_file(file, ec)) {
        BuildCache::global().recordMissing(file.string());
        return std::nullopt;
    }
    BuildCache::global().record(file.string());
    return readManifestFile(file, error);
}

} // namespace Omniscript