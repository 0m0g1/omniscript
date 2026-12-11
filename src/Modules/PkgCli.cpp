// src/PkgCli.cpp
#include <omniscript/Modules/PkgCli.h>
#include <omniscript/Modules/PkgFetch.h>
#include <omniscript/Modules/PackageManifest.h>
#include <omniscript/Modules/Lockfile.h>
#include <omniscript/Modules/Sha256.h>

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <regex>
#include <set>
#include <sstream>
#include <string>
#include <vector>

namespace fs = std::filesystem;

namespace Omniscript {
namespace {

// ---------------------------------------------------------------------------
// small helpers
// ---------------------------------------------------------------------------
bool readText(const fs::path& p, std::string& out) {
    std::ifstream in(p, std::ios::binary);
    if (!in) return false;
    std::ostringstream ss;
    ss << in.rdbuf();
    out = ss.str();
    return true;
}

bool writeText(const fs::path& p, const std::string& text) {
    std::ofstream out(p, std::ios::binary | std::ios::trunc);
    out << text;
    out.close();
    return static_cast<bool>(out);
}

std::string jsonString(const std::string& s) {
    std::string out = "\"";
    for (unsigned char c : s) {
        switch (c) {
            case '"':  out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n";  break;
            case '\r': out += "\\r";  break;
            case '\t': out += "\\t";  break;
            default:
                if (c < 0x20) { char buf[8]; std::snprintf(buf, sizeof(buf), "\\u%04x", c); out += buf; }
                else out += static_cast<char>(c);
        }
    }
    return out + "\"";
}

// True if the JSONC text has a // or /* comment outside a string (a rewrite would lose it).
bool hasComments(const std::string& t) {
    bool inString = false;
    for (size_t i = 0; i < t.size(); ++i) {
        const char c = t[i];
        if (inString) {
            if (c == '\\') ++i;
            else if (c == '"') inString = false;
        } else if (c == '"') {
            inString = true;
        } else if (c == '/' && i + 1 < t.size() && (t[i + 1] == '/' || t[i + 1] == '*')) {
            return true;
        }
    }
    return false;
}

// Aliases are written as identifiers in `import alias.module;`, so they must be identifiers.
bool validAlias(const std::string& a) {
    if (a.empty() || !(std::isalpha(static_cast<unsigned char>(a[0])) || a[0] == '_')) return false;
    return std::all_of(a.begin(), a.end(), [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '_'; });
}

bool validPackageName(const std::string& n) {
    return !n.empty() && std::all_of(n.begin(), n.end(), [](char c) {
        return std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '-' || c == '.';
    });
}

// The import line suggested to users: module Lib = import "lib";
std::string importLine(const std::string& alias) {
    std::string name = alias;
    name[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(name[0])));
    return "module " + name + " = import \"" + alias + "\";";
}

std::string dependencyJson(const Dependency& d) {
    const bool renamed = !d.package.empty() && d.package != d.alias;
    auto field = [](const char* k, const std::string& v) { return std::string(k) + ": " + jsonString(v); };
    std::vector<std::string> parts;
    switch (d.kind) {
        case Dependency::Kind::Registry:
            if (!renamed) return jsonString(d.version);
            parts.push_back(field("\"package\"", d.package));
            parts.push_back(field("\"version\"", d.version));
            break;
        case Dependency::Kind::Path:
            parts.push_back(field("\"path\"", d.location));
            if (renamed) parts.push_back(field("\"package\"", d.package));
            break;
        case Dependency::Kind::Url:
            parts.push_back(field("\"url\"", d.location));
            parts.push_back(field("\"integrity\"", d.integrity));
            if (!d.version.empty()) parts.push_back(field("\"version\"", d.version));
            if (renamed) parts.push_back(field("\"package\"", d.package));
            break;
        case Dependency::Kind::Git:
            parts.push_back(field("\"git\"", d.location));
            if (!d.version.empty()) parts.push_back(field("\"version\"", d.version));
            if (renamed) parts.push_back(field("\"package\"", d.package));
            break;
    }
    std::string out = "{ ";
    for (size_t i = 0; i < parts.size(); ++i) out += (i ? ", " : "") + parts[i];
    return out + " }";
}

std::string depsBlock(const char* key, const std::map<std::string, Dependency>& deps) {
    if (deps.empty()) return std::string("  ") + jsonString(key) + ": {}";
    std::string out = std::string("  ") + jsonString(key) + ": {\n";
    size_t i = 0;
    for (const auto& [alias, dep] : deps)
        out += "    " + jsonString(alias) + ": " + dependencyJson(dep) + (++i < deps.size() ? ",\n" : "\n");
    return out + "  }";
}

std::string manifestJson(const PackageManifest& m) {
    std::string out = "{\n";
    out += "  \"name\": " + jsonString(m.name) + ",\n";
    out += "  \"version\": " + jsonString(m.version) + ",\n";
    out += "  \"edition\": " + jsonString(m.edition) + ",\n";
    out += "  \"main\": " + jsonString(m.main) + ",\n";
    out += depsBlock("dependencies", m.dependencies);
    if (!m.devDependencies.empty()) out += ",\n" + depsBlock("devDependencies", m.devDependencies);
    return out + "\n}\n";
}

// ---------------------------------------------------------------------------
// Comment-keeping edits of omni.json: only the dependency entries that changed are touched.
// ---------------------------------------------------------------------------
bool sameDependency(const Dependency& a, const Dependency& b) {
    return a.kind == b.kind && a.package == b.package && a.location == b.location &&
           a.version == b.version && a.integrity == b.integrity;
}

struct JsonMember {
    std::string key;
    size_t keyStart = 0, valStart = 0, valEnd = 0;
    size_t comma = std::string::npos;   // position of the comma after the value, if any
};

struct JsonObjectView {
    size_t open = 0, close = 0;
    std::vector<JsonMember> members;
};

class ManifestText {
public:
    explicit ManifestText(std::string& text) : t(text) {}

    // Makes the `section` object ("dependencies") hold `after`, given that it holds `before` now.
    // False when the text is not shaped as expected; the caller then rewrites the whole file.
    bool syncSection(const char* section, const std::map<std::string, Dependency>& before,
                     const std::map<std::string, Dependency>& after) {
        JsonObjectView obj;
        if (!find(section, obj)) return before.empty() && after.empty();

        for (bool again = true; again;) {   // drop what is gone (one edit, then look again)
            again = false;
            if (!find(section, obj)) return false;
            for (size_t i = obj.members.size(); i-- > 0 && !again;)
                if (!after.count(obj.members[i].key)) { removeMember(obj, i); again = true; }
        }

        if (!find(section, obj)) return false;
        for (size_t i = obj.members.size(); i-- > 0;) {   // last first, so earlier positions stay valid
            const JsonMember& m = obj.members[i];
            const auto want = after.at(m.key);
            const auto had = before.find(m.key);
            if (had != before.end() && sameDependency(had->second, want)) continue;
            const std::string json = dependencyJson(want);
            t.replace(m.valStart, m.valEnd - m.valStart, json);
        }

        for (const auto& [alias, dep] : after) {   // then add what is new, at the end
            if (!find(section, obj)) return false;
            bool present = false;
            for (const auto& m : obj.members) present = present || m.key == alias;
            if (!present) append(obj, jsonString(alias) + ": " + dependencyJson(dep));
        }
        return true;
    }

private:
    std::string& t;
    static constexpr size_t npos = std::string::npos;

    std::string eol() const { return t.find("\r\n") != npos ? "\r\n" : "\n"; }

    size_t skip(size_t i) const {   // whitespace and comments
        while (i < t.size()) {
            if (std::isspace(static_cast<unsigned char>(t[i]))) ++i;
            else if (t.compare(i, 2, "//") == 0) i = std::min(t.find('\n', i), t.size());
            else if (t.compare(i, 2, "/*") == 0) { const size_t e = t.find("*/", i + 2); i = e == npos ? t.size() : e + 2; }
            else break;
        }
        return i;
    }
    size_t stringEnd(size_t i) const {   // index of the closing quote (t.size() if none)
        for (++i; i < t.size() && t[i] != '"'; ++i)
            if (t[i] == '\\') ++i;
        return std::min(i, t.size());
    }
    size_t valueEnd(size_t i) const {   // one past the value starting at i, or npos
        if (i >= t.size()) return npos;
        if (t[i] == '"') { const size_t e = stringEnd(i); return e < t.size() ? e + 1 : npos; }
        if (t[i] == '{' || t[i] == '[') {
            int depth = 0;
            for (size_t j = i; j < t.size();) {
                if (t[j] == '"') { const size_t e = stringEnd(j); if (e >= t.size()) return npos; j = e + 1; continue; }
                const size_t s = skip(j);
                if (s != j) { j = s; continue; }
                if (t[j] == '{' || t[j] == '[') ++depth;
                else if ((t[j] == '}' || t[j] == ']') && --depth == 0) return j + 1;
                ++j;
            }
            return npos;
        }
        size_t j = i;
        while (j < t.size() && !std::isspace(static_cast<unsigned char>(t[j])) && t[j] != ',' && t[j] != '}' &&
               t[j] != ']' && t.compare(j, 2, "//") != 0 && t.compare(j, 2, "/*") != 0) ++j;
        return j > i ? j : npos;
    }

    bool object(size_t open, JsonObjectView& out) const {
        if (open >= t.size() || t[open] != '{') return false;
        out = JsonObjectView{};
        out.open = open;
        size_t i = open + 1;
        for (;;) {
            i = skip(i);
            if (i >= t.size()) return false;
            if (t[i] == '}') { out.close = i; return true; }
            if (t[i] != '"') return false;
            const size_t e = stringEnd(i);
            if (e >= t.size()) return false;
            JsonMember m;
            m.key = t.substr(i + 1, e - i - 1);
            m.keyStart = i;
            size_t j = skip(e + 1);
            if (j >= t.size() || t[j] != ':') return false;
            m.valStart = skip(j + 1);
            m.valEnd = valueEnd(m.valStart);
            if (m.valEnd == npos) return false;
            const size_t k = skip(m.valEnd);
            if (k < t.size() && t[k] == ',') { m.comma = k; i = k + 1; } else i = k;
            out.members.push_back(m);
        }
    }

    bool find(const char* section, JsonObjectView& out) const {
        JsonObjectView root;
        if (!object(skip(t.compare(0, 3, "\xEF\xBB\xBF") == 0 ? 3 : 0), root)) return false;
        for (size_t i = root.members.size(); i-- > 0;)
            if (root.members[i].key == section) return object(root.members[i].valStart, out);
        return false;
    }

    size_t lineStart(size_t pos) const {
        if (pos == 0) return 0;
        const size_t n = t.rfind('\n', pos - 1);
        return n == npos ? 0 : n + 1;
    }
    size_t lineStartIfBlank(size_t pos) const {   // start of pos's line when only blanks precede pos on it
        const size_t ls = lineStart(pos);
        for (size_t i = ls; i < pos; ++i)
            if (t[i] != ' ' && t[i] != '\t') return pos;
        return ls;
    }
    std::string indentOf(size_t pos) const {
        const size_t ls = lineStart(pos);
        size_t e = ls;
        while (e < t.size() && (t[e] == ' ' || t[e] == '\t')) ++e;
        return t.substr(ls, e - ls);
    }

    void removeMember(const JsonObjectView& obj, size_t index) {
        const JsonMember& m = obj.members[index];
        size_t j = m.comma != npos ? m.comma + 1 : m.valEnd;
        while (j < t.size() && (t[j] == ' ' || t[j] == '\t')) ++j;
        bool wholeLine = j >= t.size() || t[j] == '\n' || t[j] == '\r';
        if (!wholeLine && t.compare(j, 2, "//") == 0) {   // a trailing // comment belongs to the entry
            j = std::min(t.find('\n', j), t.size());
            if (j > 0 && t[j - 1] == '\r') --j;
            wholeLine = true;
        }
        size_t start = m.keyStart, stop = j;
        if (wholeLine) {
            if (j < t.size() && t[j] == '\r') ++j;
            if (j < t.size() && t[j] == '\n') ++j;
            start = lineStartIfBlank(m.keyStart);
            stop = j;
        }
        t.erase(start, stop - start);
        // The new last entry must not keep a comma that now separates nothing.
        if (m.comma == npos && index > 0 && obj.members[index - 1].comma != npos)
            t.erase(obj.members[index - 1].comma, 1);
    }

    void append(const JsonObjectView& obj, const std::string& entry) {
        const std::string nl = eol();
        if (obj.members.empty()) {
            const size_t ls = lineStartIfBlank(obj.close);
            if (ls < obj.close) {   // the closing brace starts its own line
                t.insert(ls, t.substr(ls, obj.close - ls) + "  " + entry + nl);
            } else {                // {} on one line
                const std::string indent = indentOf(obj.open);
                t.insert(obj.close, nl + indent + "  " + entry + nl + indent);
            }
            return;
        }
        const JsonMember& last = obj.members.back();
        const size_t after = last.comma != npos ? last.comma + 1 : last.valEnd;
        const size_t lineEnd = t.find('\n', after);
        const bool oneLine = lineEnd == npos || lineEnd > obj.close;
        const std::string trailing = last.comma != npos ? "," : "";   // keep a trailing-comma style
        if (oneLine) {
            if (last.comma == npos) t.insert(last.valEnd, ", " + entry);
            else t.insert(after, " " + entry + trailing);
            return;
        }
        const size_t at = (lineEnd > 0 && t[lineEnd - 1] == '\r') ? lineEnd - 1 : lineEnd;
        t.insert(at, nl + indentOf(last.keyStart) + entry + trailing);
        if (last.comma == npos) t.insert(last.valEnd, ",");
    }
};

bool sameDependencies(const std::map<std::string, Dependency>& a, const std::map<std::string, Dependency>& b) {
    if (a.size() != b.size()) return false;
    for (const auto& [alias, dep] : a) {
        const auto it = b.find(alias);
        if (it == b.end() || !sameDependency(dep, it->second)) return false;
    }
    return true;
}

// Updates <root>/omni.json from the manifest. Comments, formatting and fields this tool does not know survive:
// only the dependency entries that changed are edited. If the file is not shaped as expected, or the edit does
// not read back as intended, it is rewritten whole and the previous file is saved as omni.json.bak.
bool saveManifest(const PackageManifest& m) {
    const fs::path file = fs::path(m.root) / "omni.json";
    std::string old;
    if (readText(file, old)) {
        std::string error;
        auto before = readManifestInDir(m.root, error);
        if (before && before->name == m.name && before->version == m.version &&
            before->edition == m.edition && before->main == m.main) {
            std::string text = old;
            ManifestText editor(text);
            if (editor.syncSection("dependencies", before->dependencies, m.dependencies) &&
                editor.syncSection("devDependencies", before->devDependencies, m.devDependencies)) {
                if (text == old) return true;
                if (writeText(file, text)) {
                    auto check = readManifestInDir(m.root, error);
                    if (check && sameDependencies(check->dependencies, m.dependencies) &&
                        sameDependencies(check->devDependencies, m.devDependencies))
                        return true;
                }
            }
        }
        writeText(fs::path(m.root) / "omni.json.bak", old);
        if (hasComments(old))
            std::cerr << "note: omni.json had comments that could not be kept. The old file is saved as omni.json.bak\n";
    }
    if (!writeText(file, manifestJson(m))) {
        std::cerr << "error: cannot write " << file.string() << "\n";
        return false;
    }
    return true;
}

std::optional<PackageManifest> currentManifest() {
    std::string error;
    auto m = findManifest(fs::current_path().string(), error);
    if (!m) {
        std::cerr << (error.empty() ? "error: no omni.json found here or in a parent folder (run `os pkg init`)" : "error: " + error) << "\n";
    }
    return m;
}

struct Args {
    std::vector<std::string> positional;
    std::map<std::string, std::string> options;   // --path x, --package y
    std::set<std::string> flags;
};

Args parseArgs(int argc, char* argv[], int first) {
    Args a;
    for (int i = first; i < argc; ++i) {
        const std::string s = argv[i];
        if (s.rfind("--", 0) == 0) {
            if ((s == "--path" || s == "--package" || s == "--url") && i + 1 < argc) a.options[s] = argv[++i];
            else a.flags.insert(s);
        } else {
            a.positional.push_back(s);
        }
    }
    return a;
}

void usage(std::ostream& out) {
    out << "Usage: os pkg <command>\n"
           "  init [name] [--lib]                           create a program, or with --lib a publishable library\n"
           "  add <alias> --path <folder> [--package <name>] add a local dependency\n"
           "  add <alias> --url <https .tar.gz>             download a dependency\n"
           "  add [alias] github:user/repo[@tag|@^1.2|@~1.2] download from GitHub (no tag: newest)\n"
           "  update [alias] [tag|range]                    move to a newer tag; no alias: all ranged ones\n"
           "  publish [patch|minor|major|x.y.z] [--dry-run] bump the version, tag and push (needs git)\n"
           "  remove <alias>                                remove a dependency\n"
           "  tree [--json]                                 show the dependency tree\n"
           "  install [--locked]                            check dependencies and write omni.lock.json\n"
           "                                                (--locked: only verify it)\n"
           "Shortcuts: `os pckg` = `os pkg`; `os i` / `os install` = `os pkg install`;\n"
           "           `os i github:user/repo` adds it\n";
}

// ---------------------------------------------------------------------------
// commands
// ---------------------------------------------------------------------------
bool expandGithub(const std::string& spec, std::string& url, std::string& range, std::string& error);   // defined below
int cmdInstall(const Args& args);   // defined below; add/remove refresh the lockfile through it

int cmdInit(const Args& args) {
    const fs::path cwd = fs::current_path();
    if (fs::exists(cwd / "omni.json")) {
        std::cerr << "error: omni.json already exists in " << cwd.string() << "\n";
        return 1;
    }
    std::string name = args.positional.size() > 1 ? args.positional[1] : cwd.filename().string();
    if (args.positional.size() <= 1) {
        for (auto& c : name) if (!(std::isalnum(static_cast<unsigned char>(c)) || c == '_' || c == '-' || c == '.')) c = '-';
        if (name.empty()) name = "app";
    }
    if (!validPackageName(name)) {
        std::cerr << "error: '" << name << "' is not a valid package name (letters, digits, '_', '-', '.')\n";
        return 1;
    }

    PackageManifest m;
    m.name = name;
    m.version = "0.1.0";
    m.root = cwd.string();
    if (!saveManifest(m)) return 1;

    const bool lib = args.flags.count("--lib") > 0;
    const fs::path mainFile = cwd / "src" / (lib ? "mod.os" : "main.os");
    std::error_code ec;
    fs::create_directories(mainFile.parent_path(), ec);
    if (lib && !fs::exists(cwd / ".gitignore")) writeText(cwd / ".gitignore", ".omni/\n.oscache/\nomni.json.bak\n");
    if (!fs::exists(mainFile)) {
        writeText(mainFile, lib ? "function answer() => int {\n    return 42;\n}\n" :
            "module Console = import \"standard/1/Console.os\";\n\n"
            "function main() => int {\n"
            "    Console.println(\"Hello from " + name + "\");\n"
            "    return 0;\n"
            "}\n");
    }
    if (lib) std::cout << "created omni.json (" << name << "@0.1.0) and src/mod.os\n"
                       << "publish it with: os pkg publish 0.1.0\n";
    else std::cout << "created omni.json (" << name << "@0.1.0) and src/main.os\n"
                   << "run it with: os src/main.os\n";
    return 0;
}

int cmdAdd(const Args& args) {
    const bool hub = args.positional.size() > 2 && args.positional[2].rfind("github:", 0) == 0;
    if (args.positional.size() < 2 || args.options.count("--path") + args.options.count("--url") + hub != 1) {
        std::cerr << "usage: os pkg add <alias> --path <folder> [--package <name>]\n"
                     "   or: os pkg add <alias> --url <https .tar.gz>\n";
        return 2;
    }
    const std::string alias = args.positional[1];
    if (!validAlias(alias) || alias == "std" || alias == "standard") {
        std::cerr << "error: '" << alias << "' cannot be a dependency alias: use letters, digits and '_' "
                     "(no '.'), not starting with a digit, and not 'std'\n";
        return 1;
    }
    auto manifest = currentManifest();
    if (!manifest) return 1;
    if (manifest->dependencies.count(alias) || manifest->devDependencies.count(alias)) {
        std::cerr << "error: dependency '" << alias << "' already exists. Give the new one another name: os i <alias> github:user/repo\n"
                     "       or remove the old one first: os pkg remove " << alias << "\n";
        return 1;
    }

    if (hub || args.options.count("--url")) {
        Dependency dep;
        dep.alias = alias;
        dep.kind = Dependency::Kind::Url;
        std::string error;
        if (!hub) dep.location = args.options.at("--url");
        else if (!expandGithub(args.positional[2], dep.location, dep.version, error)) {
            std::cerr << "error: " << error << "\n";
            return 1;
        }
        if (!fetchPackage(dep.location, manifest->root, dep.integrity, error)) {
            std::cerr << "error: " << error << "\n";
            return 1;
        }
        auto got = readManifestInDir(packageStoreDir(manifest->root, dep.integrity).string(), error);
        if (!got) { std::cerr << "error: " << error << "\n"; return 1; }
        dep.package = got->name;
        manifest->dependencies[alias] = dep;
        if (!saveManifest(*manifest)) return 1;
        std::cout << "added " << alias << " (" << got->name << "@" << got->version << ")\n"
                  << "use it with: " << importLine(alias) << "\n";
        return cmdInstall(Args{});   // keep omni.lock.json in step with omni.json
    }

    std::error_code ec;
    const fs::path target = fs::weakly_canonical(fs::absolute(args.options.at("--path"), ec), ec);
    if (!fs::is_directory(target, ec)) {
        std::cerr << "error: " << target.string() << " is not a folder\n";
        return 1;
    }
    if (fs::equivalent(target, fs::path(manifest->root), ec)) {
        std::cerr << "error: a package cannot depend on itself\n";
        return 1;
    }
    fs::path rel = fs::relative(target, fs::path(manifest->root), ec);
    const std::string location = (ec || rel.empty()) ? target.generic_string() : rel.generic_string();

    std::string error;
    auto depManifest = readManifestInDir(target.string(), error);
    if (!error.empty()) {
        std::cerr << "error: " << error << "\n";
        return 1;
    }
    if (!fs::is_directory(target / "src", ec))
        std::cerr << "warning: " << target.string() << " has no src/ folder; imports will not find any module there\n";
    if (!depManifest)
        std::cerr << "warning: " << target.string() << " has no omni.json; its name and version are unknown\n";

    Dependency dep;
    dep.alias = alias;
    dep.package = args.options.count("--package") ? args.options.at("--package") : alias;
    dep.kind = Dependency::Kind::Path;
    dep.location = location;
    manifest->dependencies[alias] = dep;
    if (!saveManifest(*manifest)) return 1;

    std::cout << "added " << alias << " -> " << location;
    if (depManifest) std::cout << "  (" << depManifest->name << "@" << depManifest->version << ")";
    std::cout << "\nuse it with: " << importLine(alias) << "\n";
    return cmdInstall(Args{});
}

int cmdRemove(const Args& args) {
    if (args.positional.size() < 2) { std::cerr << "usage: os pkg remove <alias>\n"; return 2; }
    const std::string alias = args.positional[1];
    auto manifest = currentManifest();
    if (!manifest) return 1;
    const size_t n = manifest->dependencies.erase(alias) + manifest->devDependencies.erase(alias);
    if (n == 0) { std::cerr << "error: no dependency '" << alias << "'\n"; return 1; }
    if (!saveManifest(*manifest)) return 1;
    std::cout << "removed " << alias << "\n";
    return cmdInstall(Args{});   // drops the removed package from omni.lock.json
}

// The folder a path or url dependency of `m` lives in.
fs::path dependencyDir(const PackageManifest& m, const Dependency& dep, const fs::path& projectRoot) {
    if (dep.kind == Dependency::Kind::Url) return packageStoreDir(projectRoot, dep.integrity);
    return (fs::path(m.root) / dep.location).lexically_normal();
}

// A downloaded package must not point at folders on this machine.
bool isDownloaded(const PackageManifest& m, const fs::path& projectRoot) {
    const std::string rel = fs::path(m.root).lexically_relative(projectRoot).generic_string();
    return rel.rfind(".omni/packages/", 0) == 0;
}

struct TreeState {
    fs::path root;                                     // the project folder (holds .omni/packages)
    std::set<std::string> stack;                       // folders on the current path (cycle check)
    std::set<std::string> printed;                     // folders already expanded (shown with "(*)" afterwards)
    std::map<std::string, std::string> claimed;        // "name@version" -> folder
    int problems = 0;
    int packages = 0;
};

void walkTree(const PackageManifest& m, const std::string& prefix, TreeState& st, bool print) {
    size_t i = 0;
    for (const auto& [alias, dep] : m.dependencies) {
        const bool last = ++i == m.dependencies.size();
        const std::string branch = prefix + (last ? "`-- " : "|-- ");
        const std::string childPrefix = prefix + (last ? "    " : "|   ");
        auto line = [&](const std::string& text) { if (print) std::cout << branch << text << "\n"; };

        if (dep.kind != Dependency::Kind::Path && dep.kind != Dependency::Kind::Url) {
            line(alias + "  (registry/git sources are not supported yet)");
            ++st.problems;
            continue;
        }
        if (dep.kind == Dependency::Kind::Path && isDownloaded(m, st.root)) {
            line(alias + "  (a downloaded package cannot use path dependencies)");
            ++st.problems;
            continue;
        }
        std::error_code ec;
        const fs::path dir = dependencyDir(m, dep, st.root);
        if (!fs::is_directory(dir, ec)) {
            line(alias + (dep.kind == Dependency::Kind::Url ? "  NOT DOWNLOADED (run `os pkg install`)" : "  MISSING folder " + dir.string()));
            ++st.problems;
            continue;
        }
        std::string error;
        auto sub = readManifestInDir(dir.string(), error);
        if (!error.empty()) {
            line(alias + "  invalid omni.json: " + error);
            ++st.problems;
            continue;
        }
        const std::string key = fs::weakly_canonical(dir, ec).generic_string();
        if (!sub) {
            line(alias + "  (no omni.json)  " + dep.location);
            if (st.printed.insert(key).second) ++st.packages;
            continue;
        }
        const std::string id = sub->name + "@" + (sub->version.empty() ? "0" : sub->version);
        std::string label = alias + " -> " + id + "  " + dep.location;
        if (st.stack.count(key)) {
            line(label + "  (CYCLE)");
            ++st.problems;
            continue;
        }
        auto claim = st.claimed.emplace(id, key);
        const bool bothDownloaded = !claim.second && key.find("/.omni/packages/") != std::string::npos &&
                                    claim.first->second.find("/.omni/packages/") != std::string::npos;
        if (!claim.second && claim.first->second != key && !bothDownloaded) {
            line(label + "  (CONFLICT: " + id + " is also at " + claim.first->second + ")");
            ++st.problems;
            continue;
        }
        if (!st.printed.insert(key).second) {
            line(label + "  (*)");
            continue;
        }
        ++st.packages;
        line(label);
        st.stack.insert(key);
        walkTree(*sub, childPrefix, st, print);
        st.stack.erase(key);
    }
}

std::string jsonQuote(const std::string& text) {
    std::string out = "\"";
    for (const unsigned char c : text) {
        if (c == '"' || c == '\\') out += '\\';
        if (c < 0x20) {
            char escape[8];
            std::snprintf(escape, sizeof escape, "\\u%04x", c);
            out += escape;
        } else {
            out += static_cast<char>(c);
        }
    }
    return out + "\"";
}

// True when following `m`'s dependencies leads back to a folder already on `stack`.
bool hasCycle(const PackageManifest& m, const fs::path& rootDir, std::set<std::string>& stack,
              std::set<std::string>& cleared) {
    for (const auto& [alias, dep] : m.dependencies) {
        if (dep.kind != Dependency::Kind::Path && dep.kind != Dependency::Kind::Url) continue;
        std::error_code ec;
        const fs::path dir = dependencyDir(m, dep, rootDir);
        const std::string key = fs::weakly_canonical(dir, ec).generic_string();
        if (stack.count(key)) return true;
        if (cleared.count(key)) continue;
        std::string error;
        auto sub = readManifestInDir(dir.string(), error);
        if (!sub || !error.empty()) continue;
        stack.insert(key);
        const bool found = hasCycle(*sub, rootDir, stack, cleared);
        stack.erase(key);
        if (found) return true;
        cleared.insert(key);
    }
    return false;
}

// `pkg tree --json`: the direct dependencies and devDependencies. Only reads; never downloads.
void printTreeJson(const PackageManifest& root) {
    std::error_code ec;
    const std::string rootKey = fs::weakly_canonical(fs::path(root.root), ec).generic_string();
    std::string items;
    for (const auto* group : {&root.dependencies, &root.devDependencies}) {
        for (const auto& [alias, dep] : *group) {
            std::string version, problem;
            if (dep.kind != Dependency::Kind::Path && dep.kind != Dependency::Kind::Url) {
                problem = "unsupported source";
            } else {
                const fs::path dir = dependencyDir(root, dep, root.root);
                if (!fs::is_directory(dir, ec)) {
                    problem = dep.kind == Dependency::Kind::Url ? "not downloaded" : "missing folder";
                } else {
                    std::string error;
                    auto sub = readManifestInDir(dir.string(), error);
                    if (!error.empty()) {
                        problem = "invalid omni.json";
                    } else if (sub) {
                        version = sub->version;
                        std::set<std::string> stack{rootKey}, cleared;
                        const std::string key = fs::weakly_canonical(dir, ec).generic_string();
                        const bool self = !stack.insert(key).second;
                        if (self || hasCycle(*sub, root.root, stack, cleared)) problem = "cycle";
                    }
                }
            }
            if (!items.empty()) items += ",";
            items += "{\"alias\":" + jsonQuote(alias) + ",\"version\":" + jsonQuote(version) +
                     ",\"problem\":" + jsonQuote(problem) + "}";
        }
    }
    std::cout << "{\"dependencies\":[" << items << "]}\n";
}

int cmdTree(const Args& args) {
    auto manifest = currentManifest();
    if (!manifest) return 1;
    if (args.flags.count("--json")) {
        printTreeJson(*manifest);
        return 0;
    }
    TreeState st;
    st.root = manifest->root;
    std::error_code ec;
    st.stack.insert(fs::weakly_canonical(fs::path(manifest->root), ec).generic_string());
    st.claimed[manifest->name + "@" + (manifest->version.empty() ? "0" : manifest->version)] =
        fs::weakly_canonical(fs::path(manifest->root), ec).generic_string();
    std::cout << manifest->name << "@" << (manifest->version.empty() ? "0" : manifest->version)
                  << "  (" << manifest->root << ")\n";
    if (manifest->dependencies.empty()) std::cout << "(no dependencies)\n";
    walkTree(*manifest, "", st, true);
    return 0;
}

// ---------------------------------------------------------------------------
// lockfile
// ---------------------------------------------------------------------------

// Hash of omni.json and everything under src/ and native/ (relative path + content, sorted). CRLF counts as LF so a
// checkout with git's autocrlf gives the same hash. Names starting with '.' (.oscache etc.) are skipped.
bool packageIntegrity(const fs::path& root, std::string& out, std::string& error) {
    std::map<std::string, fs::path> files;
    std::error_code ec;
    if (fs::is_regular_file(root / "omni.json", ec)) files["omni.json"] = root / "omni.json";
    for (const char* folder : {"src", "native"}) {
        if (!fs::is_directory(root / folder, ec)) continue;
        fs::recursive_directory_iterator it(root / folder, ec), end;
        for (; !ec && it != end; it.increment(ec)) {
            if (it->path().filename().string().rfind(".", 0) == 0) {
                if (it->is_directory(ec)) it.disable_recursion_pending();
                continue;
            }
            if (it->is_regular_file(ec)) files[it->path().lexically_relative(root).generic_string()] = it->path();
        }
        if (ec) { error = "cannot list " + (root / folder).string() + ": " + ec.message(); return false; }
    }
    std::string listing;
    for (const auto& [name, file] : files) {
        std::string text, normal;
        if (!readText(file, text)) { error = "cannot read " + file.string(); return false; }
        if (name.rfind("native/", 0) == 0 && text.find('\0') != std::string::npos) normal = text;   // binary: hash as is
        else for (size_t i = 0; i < text.size(); ++i)
            if (!(text[i] == '\r' && i + 1 < text.size() && text[i + 1] == '\n')) normal += text[i];
        listing += name + '\0' + sha256Hex(normal) + '\n';
    }
    out = "sha256-" + sha256Hex(listing);
    return true;
}

// Adds every dependency of `m` to the lockfile and returns their "name@version" keys in `keys`.
// Call only after walkTree reported no problems (so there are no cycles or missing folders).
bool lockDependencies(const PackageManifest& m, const fs::path& rootDir, Lockfile& lock,
                      std::vector<std::string>& keys, std::string& error) {
    for (const auto& [alias, dep] : m.dependencies) {
        const fs::path dir = dependencyDir(m, dep, rootDir);
        auto sub = readManifestInDir(dir.string(), error);
        if (!error.empty()) return false;

        LockedPackage p;
        p.name = sub ? sub->name : (dep.package.empty() ? alias : dep.package);
        p.version = sub ? (sub->version.empty() ? "0" : sub->version) : "path";
        std::error_code ec;
        const fs::path rel = fs::relative(dir, rootDir, ec);
        p.source = dep.kind == Dependency::Kind::Url
                       ? "url+" + dep.location
                       : "path+" + ((ec || rel.empty()) ? dir.generic_string() : rel.generic_string());

        // Two downloaded packages may share a name and version: the later ones get "+2", "+3".
        const std::string base = p.name + "@" + p.version;
        std::string key = base;
        auto seen = lock.packages.find(key);
        for (int n = 2; seen != lock.packages.end() && seen->second.source != p.source &&
                        dep.kind == Dependency::Kind::Url && seen->second.source.rfind("url+", 0) == 0; ++n) {
            key = base + "+" + std::to_string(n);
            seen = lock.packages.find(key);
        }
        keys.push_back(key);
        if (seen != lock.packages.end()) {
            if (seen->second.source != p.source) {
                error = key + " is in two folders: " + seen->second.source + " and " + p.source;
                return false;
            }
            continue;
        }
        if (dep.kind == Dependency::Kind::Url) p.integrity = dep.integrity;
        else if (!packageIntegrity(dir, p.integrity, error)) return false;
        if (sub && !lockDependencies(*sub, rootDir, lock, p.dependencies, error)) return false;
        std::sort(p.dependencies.begin(), p.dependencies.end());
        lock.packages[key] = p;
    }
    return true;
}

// Prints every difference; returns how many there are.
int lockDifferences(const Lockfile& old, const Lockfile& now) {
    int n = 0;
    for (const auto& [key, p] : now.packages) {
        const auto it = old.packages.find(key);
        const char* what = nullptr;
        if (it == old.packages.end()) what = "not in the lockfile";
        else if (it->second.source != p.source) what = "moved to another folder";
        else if (it->second.integrity != p.integrity) what = "files changed";
        else if (it->second.dependencies != p.dependencies) what = "dependencies changed";
        if (what) { std::cerr << "  " << key << ": " << what << "\n"; ++n; }
    }
    for (const auto& [key, p] : old.packages)
        if (!now.packages.count(key)) { std::cerr << "  " << key << ": locked but no longer used\n"; ++n; }
    return n;
}

// Downloads every url dependency that is missing or altered, including those of dependencies.
bool fetchMissing(const PackageManifest& m, const fs::path& root, std::set<std::string>& seen, std::string& error) {
    for (const auto& [alias, dep] : m.dependencies) {
        if (dep.kind != Dependency::Kind::Url && dep.kind != Dependency::Kind::Path) continue;
        if (dep.kind == Dependency::Kind::Path && isDownloaded(m, root)) continue;   // walkTree reports it
        const fs::path dir = dependencyDir(m, dep, root);
        std::error_code ec;
        if (!seen.insert(fs::weakly_canonical(dir, ec).generic_string()).second) continue;
        if (dep.kind == Dependency::Kind::Url) {
            std::string actual, ignored;
            if (!fs::is_directory(dir, ec) || !treeIntegrity(dir, actual, ignored) || actual != dep.integrity) {
                std::cout << "downloading " << alias << " from " << dep.location << "\n";
                std::string expected = dep.integrity;
                if (!fetchPackage(dep.location, root, expected, error)) { error = alias + ": " + error; return false; }
            }
        }
        auto sub = readManifestInDir(dir.string(), error);
        if (!error.empty()) return false;
        if (sub && !fetchMissing(*sub, root, seen, error)) return false;
    }
    return true;
}

int cmdInstall(const Args& args) {
    for (const auto& flag : args.flags)
        if (flag != "--locked") { std::cerr << "error: unknown option " << flag << "\n"; return 2; }
    const bool locked = args.flags.count("--locked") > 0;

    auto manifest = currentManifest();
    if (!manifest) return 1;
    std::error_code ec;
    const fs::path root = fs::path(manifest->root);
    const std::string rootKey = fs::weakly_canonical(root, ec).generic_string();
    std::set<std::string> seen;
    std::string error;
    if (!fetchMissing(*manifest, root, seen, error)) {
        std::cerr << "error: " << error << "\n";
        return 1;
    }
    TreeState st;
    st.root = root;
    st.stack.insert(rootKey);
    st.claimed[manifest->name + "@" + (manifest->version.empty() ? "0" : manifest->version)] = rootKey;
    walkTree(*manifest, "", st, false);
    if (st.problems) {
        std::cout << st.problems << " problem(s); run `os pkg tree` for details\n";
        return 1;
    }

    Lockfile now;
    std::vector<std::string> direct;
    if (!lockDependencies(*manifest, root, now, direct, error)) {
        std::cerr << "error: " << error << "\n";
        return 1;
    }
    const std::string file = (root / "omni.lock.json").string();
    if (locked) {
        auto old = Lockfile::read(file, error);
        if (!old) { std::cerr << "error: " << error << "\n"; return 1; }
        if (lockDifferences(*old, now)) {
            std::cerr << "error: omni.lock.json is out of date (run `os pkg install`)\n";
            return 1;
        }
        std::cout << "ok: " << now.packages.size() << " package(s) match omni.lock.json\n";
        return 0;
    }
    if (!now.write(file, error)) { std::cerr << "error: " << error << "\n"; return 1; }
    std::cout << "ok: " << now.packages.size() << " package(s) written to omni.lock.json\n";
    return 0;
}

// ---------------------------------------------------------------------------
// versions and GitHub
// ---------------------------------------------------------------------------
struct Version {
    long major = 0, minor = 0, patch = 0;
    auto operator<=>(const Version&) const = default;
    std::string str() const { return std::to_string(major) + "." + std::to_string(minor) + "." + std::to_string(patch); }
};

std::optional<Version> parseVersion(const std::string& s) {
    static const std::regex re(R"((\d{1,9})\.(\d{1,9})\.(\d{1,9}))");
    std::smatch m;
    if (!std::regex_match(s, m, re)) return std::nullopt;
    return Version{std::stol(m[1]), std::stol(m[2]), std::stol(m[3])};
}

std::string githubUrl(const std::string& repo, const std::string& tag) {
    return "https://github.com/" + repo + "/archive/refs/tags/" + tag + ".tar.gz";
}

// "^1.2.3": up to the next change of the first non-zero part. "~1.2.3": same minor. Missing parts are 0.
struct Range {
    Version from, below;
    bool contains(const Version& v) const { return v >= from && v < below; }
};

std::optional<Range> parseRange(const std::string& s) {
    static const std::regex re(R"(([\^~])v?(\d{1,9})(?:\.(\d{1,9}))?(?:\.(\d{1,9}))?)");
    std::smatch m;
    if (!std::regex_match(s, m, re)) return std::nullopt;
    Range r;
    r.from = {std::stol(m[2]), m[3].matched ? std::stol(m[3]) : 0, m[4].matched ? std::stol(m[4]) : 0};
    const Version& f = r.from;
    if (m[1] == "~") r.below = m[3].matched ? Version{f.major, f.minor + 1, 0} : Version{f.major + 1, 0, 0};
    else if (f.major > 0 || !m[3].matched) r.below = {f.major + 1, 0, 0};
    else if (f.minor > 0 || !m[4].matched) r.below = {0, f.minor + 1, 0};
    else r.below = {0, 0, f.patch + 1};
    return r;
}

// The highest vX.Y.Z (or X.Y.Z) tag of "user/repo", within `range` if one is given; pre-releases are ignored.
bool latestTag(const std::string& repo, std::string& tag, std::string& error, const std::string& range = "") {
    std::optional<Range> limit;
    if (!range.empty() && !(limit = parseRange(range))) {
        error = "'" + range + "' is not a version range (use ^1.2.3 or ~1.2.3)";
        return false;
    }
    std::string body;
    // The list git itself reads: all tags, current right after a push (the REST API can lag) and not rate limited like it.
    if (!httpGet("https://github.com/" + repo + ".git/info/refs?service=git-upload-pack", body, error)) {
        error += "\n  (cannot list the tags of " + repo + ")";
        return false;
    }
    // Lines end "refs/tags/v1.2.3"; the end-of-line check skips pre-releases such as v1.2.3-rc1.
    static const std::regex re(R"RX(refs/tags/(v?)(\d+\.\d+\.\d+)(?=\n|\^))RX");
    std::optional<Version> best;
    for (std::sregex_iterator it(body.begin(), body.end(), re), end; it != end; ++it) {
        const auto v = parseVersion((*it)[2]);
        if (v && (!limit || limit->contains(*v)) && (!best || *v > *best)) { best = v; tag = (*it)[1].str() + (*it)[2].str(); }
    }
    if (!best) {
        error = repo + (range.empty() ? " has no version tags (such as v1.0.0)" : " has no version tag matching " + range);
        return false;
    }
    return true;
}

// "github:user/repo[@tag|@^range|@~range]" -> a tag's archive url; `range` is set if one was written.
bool expandGithub(const std::string& spec, std::string& url, std::string& range, std::string& error) {
    static const std::regex re(R"(github:([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)(?:@([A-Za-z0-9_.+^~-]+))?)");
    std::smatch m;
    if (!std::regex_match(spec, m, re)) { error = "write it as github:user/repo or github:user/repo@v1.0.0"; return false; }
    std::string tag = m[2];
    if (!tag.empty() && (tag[0] == '^' || tag[0] == '~')) { range = tag; tag.clear(); }
    if (tag.empty() && !latestTag(m[1], tag, error, range)) return false;
    url = githubUrl(m[1], tag);
    return true;
}

// ---------------------------------------------------------------------------
// GitHub CLI (only used to create a missing repository)
// ---------------------------------------------------------------------------

// Asks a yes/no question. No input (a script, CI) counts as no.
bool confirm(const std::string& question) {
    std::cout << question << " [y/N] " << std::flush;
    std::string answer;
    if (!std::getline(std::cin, answer)) return false;
    return !answer.empty() && (answer[0] == 'y' || answer[0] == 'Y');
}

// Runs a command attached to this console, so it can prompt the user.
int run(const std::string& command) {
    std::cout.flush();
#ifdef _WIN32
    // cmd /c strips the outer quotes, which keeps a quoted program path intact.
    return std::system(("\"" + command + "\"").c_str());
#else
    return std::system(command.c_str());
#endif
}

// The gh command, or "" if it is not installed.
std::string findGh() {
#ifdef _WIN32
    if (run("gh --version >nul 2>&1") == 0) return "gh";
    // A fresh install is not on this process's PATH yet.
    if (const char* programs = std::getenv("ProgramFiles")) {
        const fs::path exe = fs::path(programs) / "GitHub CLI" / "gh.exe";
        std::error_code ec;
        if (fs::is_regular_file(exe, ec)) return "\"" + exe.string() + "\"";
    }
#else
    if (run("gh --version >/dev/null 2>&1") == 0) return "gh";
#endif
    return "";
}

// A signed-in gh, installing it and signing in if the user agrees. "" if not available.
std::string readyGh() {
    std::string gh = findGh();
    if (gh.empty()) {
#ifdef _WIN32
        if (confirm("GitHub CLI (gh) is not installed. Install it with winget?")) {
            if (run("winget install --id GitHub.cli -e --source winget") == 0) gh = findGh();
        }
#endif
        if (gh.empty()) {
            std::cerr << "GitHub CLI is not available; get it from https://cli.github.com\n";
            return "";
        }
    }
    if (run(gh + " auth status") != 0) {
        if (!confirm("Sign in to GitHub now?") || run(gh + " auth login --git-protocol https --web") != 0) return "";
    }
    run(gh + " auth setup-git");   // lets git push with the same sign-in
    return gh;
}

// Creates the GitHub repository and makes sure 'origin' points at it.
// `origin` is empty if there is no remote yet.
bool createRepo(const std::string& name, const std::string& origin) {
    std::string repo = name;
    if (!origin.empty()) {
        static const std::regex hub(R"(github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(\.git)?/?$)");
        std::smatch m;
        if (!std::regex_search(origin, m, hub)) return false;
        repo = m[1];
    }
    const std::string gh = readyGh();
    if (gh.empty()) return false;
    if (!confirm("Create PUBLIC GitHub repository " + repo + "?")) return false;
    return run(gh + " repo create " + repo + " --public" + (origin.empty() ? " --source . --remote origin" : "")) == 0;
}

// ---------------------------------------------------------------------------
// publish
// ---------------------------------------------------------------------------

// Runs a git command in the current folder; returns its exit code and trimmed stdout.
int git(const std::string& args, std::string* out = nullptr) {
    std::cout.flush();
#ifdef _WIN32
    FILE* pipe = _popen(("git " + args).c_str(), "r");
#else
    FILE* pipe = popen(("git " + args).c_str(), "r");
#endif
    if (!pipe) return -1;
    std::string text;
    char buf[512];
    while (std::fgets(buf, sizeof(buf), pipe)) text += buf;
#ifdef _WIN32
    const int rc = _pclose(pipe);
#else
    const int rc = pclose(pipe);
#endif
    while (!text.empty() && std::isspace(static_cast<unsigned char>(text.back()))) text.pop_back();
    if (out) *out = text;
    return rc;
}

// Replaces only the top-level "version" value, so comments and other fields in omni.json survive.
bool setVersion(std::string& json, const std::string& version) {
    int depth = 0;
    auto stringEnd = [&](size_t i) {
        for (++i; i < json.size() && json[i] != '"'; ++i)
            if (json[i] == '\\') ++i;
        return i;
    };
    auto skip = [&](size_t i) {
        while (i < json.size()) {
            if (std::isspace(static_cast<unsigned char>(json[i]))) ++i;
            else if (json.compare(i, 2, "//") == 0) i = std::min(json.find('\n', i), json.size());
            else if (json.compare(i, 2, "/*") == 0) { const size_t e = json.find("*/", i + 2); i = e == std::string::npos ? json.size() : e + 2; }
            else break;
        }
        return i;
    };
    for (size_t i = skip(0); i < json.size(); i = skip(i + 1)) {
        const char c = json[i];
        if (c == '{' || c == '[') ++depth;
        else if (c == '}' || c == ']') --depth;
        else if (c == '"') {
            const size_t end = stringEnd(i);
            if (depth == 1 && json.compare(i, end - i + 1, "\"version\"") == 0) {
                const size_t colon = skip(end + 1);
                if (colon < json.size() && json[colon] == ':') {
                    const size_t value = skip(colon + 1);
                    if (value >= json.size() || json[value] != '"') return false;
                    json.replace(value + 1, stringEnd(value) - value - 1, version);
                    return true;
                }
            }
            i = end;
        }
    }
    return false;
}

int cmdPublish(const Args& args) {
    for (const auto& flag : args.flags)
        if (flag != "--dry-run") { std::cerr << "error: unknown option " << flag << "\n"; return 2; }
    auto manifest = currentManifest();
    if (!manifest) return 1;
    auto fail = [](const std::string& why) { std::cerr << "error: " << why << "\n"; return 1; };

    const auto old = parseVersion(manifest->version);
    if (!old) return fail("version '" + manifest->version + "' in omni.json is not x.y.z");
    const std::string kind = args.positional.size() > 1 ? args.positional[1] : "patch";
    Version next = *old;
    if (kind == "major") next = {old->major + 1, 0, 0};
    else if (kind == "minor") next = {old->major, old->minor + 1, 0};
    else if (kind == "patch") ++next.patch;
    else if (auto exact = parseVersion(kind)) next = *exact;
    else return fail("use patch, minor, major or an exact x.y.z version");
    if (next < *old) return fail(next.str() + " is older than the current " + old->str());
    const std::string tag = "v" + next.str();

    std::error_code ec;
    fs::current_path(manifest->root, ec);
    if (ec) return fail("cannot enter " + manifest->root);
    if (!fs::is_regular_file("src/mod.os", ec)) return fail("src/mod.os is missing: it is what people import");
    for (const auto& [alias, dep] : manifest->dependencies)
        if (dep.kind == Dependency::Kind::Path)
            return fail("'" + alias + "' is a path dependency, which will not work for other people");

    std::string out;
    if (git("--version", &out) != 0) return fail("git is not installed (only publishing needs it)");
    const bool dryRun = args.flags.count("--dry-run") > 0;
    if (git("rev-parse --show-prefix", &out) != 0) {
        if (dryRun || !confirm("This is not a git repository. Create one and commit these files?"))
            return fail("not a git repository (run `git init` and commit first)");
        if (!fs::exists(".gitignore", ec)) writeText(".gitignore", ".omni/\n.oscache/\nomni.json.bak\n");
        if (git("init -q") != 0 || git("add .") != 0 || git("commit -q -m \"first version\"") != 0)
            return fail("git setup failed (is your git user.name and user.email set?)");
        out.clear();
        git("rev-parse --show-prefix", &out);
    }
    if (!out.empty()) return fail("omni.json must be at the top of the git repository");
    if (git("symbolic-ref --short HEAD", &out) != 0) return fail("not on a branch");
    if (git("status --porcelain", &out) != 0) return fail("git status failed");
    if (!out.empty()) return fail("commit or ignore these changes first:\n" + out);
    if (git("ls-files src/mod.os", &out) != 0 || out.empty()) return fail("src/mod.os is not committed");
    if (git("tag --list " + tag, &out) != 0 || !out.empty()) return fail("tag " + tag + " already exists");
    std::string origin;
    if (git("remote get-url origin", &origin) != 0) {
        origin.clear();
        if (dryRun || !createRepo(manifest->name, ""))
            return fail("no 'origin' remote (create a repository, then git remote add origin <url>)");
        if (git("remote get-url origin", &origin) != 0) return fail("'origin' was not added");
    }
#ifdef _WIN32
    const std::string quiet = " 2>nul";
#else
    const std::string quiet = " 2>/dev/null";
#endif
    if (git("ls-remote --tags origin refs/tags/" + tag + quiet, &out) != 0) {
        std::cout << "Cannot find the repository at " << origin << "\n"
                  << "It may not exist yet. For GitHub, it can be created for you.\n";
        if (dryRun || !createRepo(manifest->name, origin) ||
            git("ls-remote --tags origin refs/tags/" + tag, &out) != 0)
            return fail("cannot reach origin (does the repository exist, and can you access it?)");
    }
    if (!out.empty()) return fail("tag " + tag + " is already on origin");

    std::string json;
    if (!readText("omni.json", json) || !setVersion(json, next.str())) return fail("cannot find \"version\" in omni.json");
    std::cout << "version: " << old->str() << " -> " << next.str() << "\n";
    if (dryRun) { std::cout << "dry run: nothing changed\n"; return 0; }

    if (next != *old) {
        if (!writeText("omni.json", json)) return fail("cannot write omni.json");
        if (git("add omni.json") != 0 || git("commit -q -m " + tag) != 0) return fail("git commit failed");
    }
    if (git("tag " + tag) != 0) return fail("git tag failed");
    if (git("push --atomic origin HEAD refs/tags/" + tag) != 0) {
        git("tag -d " + tag);
        return fail("push failed; the version commit is kept. Fix it, then run `os pkg publish " + next.str() + "`");
    }
    std::cout << "published " << manifest->name << "@" << next.str() << "\n";
    static const std::regex hub(R"(github\.com[:/]([^/]+/[^/]+?)(\.git)?/?$)");
    std::smatch m;
    if (std::regex_search(origin, m, hub))
        std::cout << "others add it with: os pkg add <alias> github:" << m[1].str() << "@" << tag << "\n";
    return 0;
}

int cmdUpdate(const Args& args) {
    if (args.positional.size() < 2) {
        // Every dependency that has a version range moves to the newest tag inside it.
        auto manifest = currentManifest();
        if (!manifest) return 1;
        int ranged = 0;
        for (const auto& [name, dep] : manifest->dependencies) {
            if (dep.kind != Dependency::Kind::Url || dep.version.empty()) continue;
            ++ranged;
            Args one;
            one.positional = {"update", name};
            if (const int rc = cmdUpdate(one)) return rc;
        }
        if (!ranged) std::cout << "no dependency has a version range; use: os pkg update <alias> [tag]\n";
        return 0;
    }
    const std::string alias = args.positional[1];
    auto manifest = currentManifest();
    if (!manifest) return 1;
    auto fail = [](const std::string& why) { std::cerr << "error: " << why << "\n"; return 1; };
    const auto it = manifest->dependencies.find(alias);
    if (it == manifest->dependencies.end()) return fail("no dependency '" + alias + "'");
    static const std::regex re(R"(https://github\.com/([^/]+/[^/]+)/archive/refs/tags/([^/]+)\.tar\.gz)");
    std::smatch m;
    const std::string url = it->second.location;
    if (it->second.kind != Dependency::Kind::Url || !std::regex_match(url, m, re))
        return fail("only GitHub tag dependencies can be updated");

    std::string tag = args.positional.size() > 2 ? args.positional[2] : "";
    std::string error;
    if (tag.empty() && !latestTag(m[1], tag, error, it->second.version)) return fail(error);
    if (!tag.empty() && (tag[0] == '^' || tag[0] == '~')) {   // a new range
        it->second.version = tag;
        if (!latestTag(m[1], tag, error, it->second.version)) return fail(error);
        if (tag == m[2] && !saveManifest(*manifest)) return 1;
    } else if (args.positional.size() > 2) {
        it->second.version.clear();   // an exact tag replaces the range
    }
    if (tag == m[2]) { std::cout << alias << " is already at " << tag << "\n"; return 0; }

    std::string integrity;
    if (!fetchPackage(githubUrl(m[1], tag), manifest->root, integrity, error)) return fail(error);
    it->second.location = githubUrl(m[1], tag);
    it->second.integrity = integrity;
    if (!saveManifest(*manifest)) return 1;
    std::cout << alias << ": " << m[2].str() << " -> " << tag << "\n";
    return cmdInstall(Args{});
}

} // namespace

int runPkgCli(int argc, char* argv[]) {
    // argv[0] = program, argv[1] = "pkg" or "pckg", argv[2] = command. `os install` / `os i` have the command in argv[1].
    const std::string first = argv[1];
    const int start = (first == "install" || first == "i") ? 1 : 2;
    if (argc <= start) { usage(std::cout); return 2; }
    Args args = parseArgs(argc, argv, start);   // positional[0] is the command itself
    std::string cmd = argv[start];
    if (cmd == "i") cmd = "install";
    // `install <something>` means add it.
    if (cmd == "install" && (args.positional.size() > 1 || !args.options.empty())) cmd = "add";
    // `add github:user/repo` uses the repository name as the alias.
    if (cmd == "add" && args.positional.size() == 2 && args.positional[1].rfind("github:", 0) == 0) {
        const std::string spec = args.positional[1];
        const std::string path = spec.substr(0, spec.find('@'));
        std::string alias = path.substr(path.find_last_of("/:") + 1);
        for (auto& c : alias) if (!std::isalnum(static_cast<unsigned char>(c))) c = '_';
        args.positional.insert(args.positional.begin() + 1, alias);
    }
    if (cmd == "init") return cmdInit(args);
    if (cmd == "add") return cmdAdd(args);
    if (cmd == "remove" || cmd == "rm") return cmdRemove(args);
    if (cmd == "tree" || cmd == "list") return cmdTree(args);
    if (cmd == "install") return cmdInstall(args);
    if (cmd == "update") return cmdUpdate(args);
    if (cmd == "publish") return cmdPublish(args);
    if (cmd == "help" || cmd == "--help" || cmd == "-h") { usage(std::cout); return 0; }
    std::cerr << "error: unknown command 'pkg " << cmd << "'\n";
    usage(std::cerr);
    return 2;
}

} // namespace Omniscript