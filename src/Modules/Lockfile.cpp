// src/Modules/Lockfile.cpp
#include <omniscript/Modules/Lockfile.h>

#include <cctype>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <memory>
#include <sstream>

namespace Omniscript {
namespace {

// Minimal JSON reader: objects, arrays, strings and plain integers, which is all a lockfile holds.
struct Reader {
    const std::string& s;
    size_t i = 0;
    std::string error;

    bool fail(const std::string& what) {
        if (error.empty()) error = what + " at byte " + std::to_string(i);
        return false;
    }
    void space() { while (i < s.size() && std::isspace(static_cast<unsigned char>(s[i]))) ++i; }
    bool eat(char c) {
        space();
        if (i < s.size() && s[i] == c) { ++i; return true; }
        return false;
    }
    bool expect(char c) { return eat(c) || fail(std::string("expected '") + c + "'"); }

    bool string(std::string& out) {
        if (!expect('"')) return false;
        out.clear();
        while (i < s.size()) {
            const char c = s[i++];
            if (c == '"') return true;
            if (c != '\\') { out += c; continue; }
            if (i >= s.size()) break;
            const char e = s[i++];
            if (e == 'n') out += '\n';
            else if (e == 'r') out += '\r';
            else if (e == 't') out += '\t';
            else if (e == '"' || e == '\\' || e == '/') out += e;
            else if (e == 'u' && i + 4 <= s.size()) {   // the writer only emits \u for control characters
                unsigned v = 0;
                if (std::sscanf(s.substr(i, 4).c_str(), "%x", &v) != 1 || v > 0x7f) return fail("unsupported \\u escape");
                out += static_cast<char>(v);
                i += 4;
            } else return fail("bad escape");
        }
        return fail("unterminated string");
    }

    // Calls item(key) for each member; item must consume the value.
    template <class F> bool object(F item) {
        if (!expect('{')) return false;
        if (eat('}')) return true;
        do {
            std::string key;
            if (!string(key) || !expect(':') || !item(key)) return false;
        } while (eat(','));
        return expect('}');
    }

    bool strings(std::vector<std::string>& out) {
        if (!expect('[')) return false;
        if (eat(']')) return true;
        do {
            std::string v;
            if (!string(v)) return false;
            out.push_back(v);
        } while (eat(','));
        return expect(']');
    }
};

std::string quote(const std::string& s) {
    std::string out = "\"";
    for (unsigned char c : s) {
        if (c == '"' || c == '\\') { out += '\\'; out += static_cast<char>(c); }
        else if (c < 0x20) { char buf[8]; std::snprintf(buf, sizeof(buf), "\\u%04x", c); out += buf; }
        else out += static_cast<char>(c);
    }
    return out + "\"";
}

} // namespace

std::optional<Lockfile> Lockfile::read(const std::string& path, std::string& error) {
    error.clear();
    std::ifstream in(std::filesystem::path(path), std::ios::binary);
    if (!in) { error = "cannot read " + path; return std::nullopt; }
    std::ostringstream ss;
    ss << in.rdbuf();
    const std::string text = ss.str();

    Lockfile lock;
    lock.lockVersion = 0;
    Reader r{text, 0, {}};
    const bool ok = r.object([&](const std::string& key) {
        if (key == "lockVersion") {
            r.space();
            const size_t start = r.i;
            while (r.i < text.size() && std::isdigit(static_cast<unsigned char>(text[r.i]))) ++r.i;
            if (r.i == start || r.i - start > 6) return r.fail("bad lockVersion");
            lock.lockVersion = std::stoi(text.substr(start, r.i - start));
            return true;
        }
        if (key != "packages") return r.fail("unknown key '" + key + "'");
        return r.object([&](const std::string& id) {
            LockedPackage p;
            const size_t at = id.rfind('@');
            if (at == std::string::npos) return r.fail("package key without '@'");
            p.name = id.substr(0, at);
            p.version = id.substr(at + 1);
            const bool read = r.object([&](const std::string& field) {
                if (field == "source") return r.string(p.source);
                if (field == "integrity") return r.string(p.integrity);
                if (field == "dependencies") return r.strings(p.dependencies);
                return r.fail("unknown field '" + field + "'");
            });
            lock.packages[id] = p;
            return read;
        });
    });
    if (!ok) { error = path + ": " + r.error; return std::nullopt; }
    if (lock.lockVersion != 1) { error = path + ": unsupported lockVersion"; return std::nullopt; }
    return lock;
}

bool Lockfile::write(const std::string& path, std::string& error) const {
    std::string out = "{\n  \"lockVersion\": " + std::to_string(lockVersion) + ",\n  \"packages\": {";
    const char* sep = "\n";
    for (const auto& [id, p] : packages) {
        out += sep;
        out += "    " + quote(id) + ": {\n      \"source\": " + quote(p.source) +
               ",\n      \"integrity\": " + quote(p.integrity) + ",\n      \"dependencies\": [";
        for (size_t i = 0; i < p.dependencies.size(); ++i) out += (i ? ", " : "") + quote(p.dependencies[i]);
        out += "]\n    }";
        sep = ",\n";
    }
    out += packages.empty() ? "}\n}\n" : "\n  }\n}\n";

    std::ofstream file(std::filesystem::path(path), std::ios::binary | std::ios::trunc);
    file << out;
    file.close();
    if (!file) { error = "cannot write " + path; return false; }
    return true;
}

} // namespace Omniscript