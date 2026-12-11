// src/PkgFetch.cpp
#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#endif
#include <omniscript/Modules/PkgFetch.h>
#include <omniscript/Modules/Sha256.h>

#include <curl/curl.h>
#include <zlib.h>

#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <fstream>
#include <map>
#include <regex>
#include <sstream>
#include <vector>
#ifndef _WIN32
#include <sys/wait.h>
#endif

namespace fs = std::filesystem;

namespace Omniscript {
namespace {

constexpr size_t kMaxDownload = 50u * 1024 * 1024;
constexpr size_t kMaxUnpacked = 200u * 1024 * 1024;

size_t onData(char* data, size_t size, size_t count, void* user) {
    auto& out = *static_cast<std::string*>(user);
    const size_t n = size * count;
    if (out.size() + n > kMaxDownload) return 0;   // aborts the transfer
    out.append(data, n);
    return n;
}

bool download(const std::string& url, std::string& body, std::string& error, long* status = nullptr) {
    if (url.rfind("https://", 0) != 0) { error = "only https:// urls are allowed"; return false; }
    curl_global_init(CURL_GLOBAL_DEFAULT);
    CURL* c = curl_easy_init();
    if (!c) { error = "cannot start libcurl"; return false; }
    curl_easy_setopt(c, CURLOPT_URL, url.c_str());
    curl_easy_setopt(c, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(c, CURLOPT_MAXREDIRS, 10L);
    curl_easy_setopt(c, CURLOPT_FAILONERROR, 1L);
    curl_easy_setopt(c, CURLOPT_CONNECTTIMEOUT, 30L);
    curl_easy_setopt(c, CURLOPT_TIMEOUT, 300L);
    curl_easy_setopt(c, CURLOPT_USERAGENT, "omniscript-pkg");
    curl_easy_setopt(c, CURLOPT_WRITEFUNCTION, onData);
    curl_easy_setopt(c, CURLOPT_WRITEDATA, &body);
#if LIBCURL_VERSION_NUM >= 0x075500
    curl_easy_setopt(c, CURLOPT_PROTOCOLS_STR, "https");
    curl_easy_setopt(c, CURLOPT_REDIR_PROTOCOLS_STR, "https");
#else
    curl_easy_setopt(c, CURLOPT_PROTOCOLS, static_cast<long>(CURLPROTO_HTTPS));
    curl_easy_setopt(c, CURLOPT_REDIR_PROTOCOLS, static_cast<long>(CURLPROTO_HTTPS));
#endif
#ifdef CURLSSLOPT_NATIVE_CA
    curl_easy_setopt(c, CURLOPT_SSL_OPTIONS, static_cast<long>(CURLSSLOPT_NATIVE_CA));
#endif
    const CURLcode rc = curl_easy_perform(c);
    if (status) { long code = 0; curl_easy_getinfo(c, CURLINFO_RESPONSE_CODE, &code); *status = code; }
    if (rc != CURLE_OK) error = "download failed: " + std::string(curl_easy_strerror(rc));
    curl_easy_cleanup(c);
    return rc == CURLE_OK;
}

// ---------------------------------------------------------------------------
// Private repositories. GitHub answers 404 (or 401) for a private repository it will not show you. When the
// GitHub CLI (gh) is installed and signed in it can fetch the same thing with the user's own login, so `os`
// never sees or stores a token. (gh also honours GH_TOKEN, which is how CI signs in.)
// ---------------------------------------------------------------------------

// The `gh api` call that returns what `url` would have returned, for the two kinds of GitHub URL `os` uses.
// Owner, repo and tag are restricted to plain characters because the command goes through a shell.
bool ghRequestFor(const std::string& url, std::string& args) {
    static const std::regex archive(R"(https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)/archive/refs/tags/([A-Za-z0-9_.+-]+)\.tar\.gz)");
    static const std::regex refs(R"(https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)\.git/info/refs\?service=git-upload-pack)");
    std::smatch m;
    if (std::regex_match(url, m, archive)) {
        args = "\"repos/" + m[1].str() + "/" + m[2].str() + "/tarball/" + m[3].str() + "\"";
        return true;
    }
    if (std::regex_match(url, m, refs)) {
        // One "refs/tags/<name>" per line, the shape the tag reader expects from git's own listing.
        args = "\"repos/" + m[1].str() + "/" + m[2].str() + "/git/matching-refs/tags\" --paginate --jq \".[].ref\"";
        return true;
    }
    return false;
}

int exitCodeOf(int status) {
#ifdef _WIN32
    return status;
#else
    return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
#endif
}

std::string firstLine(std::string s) {
    s = s.substr(0, s.find('\n'));
    while (!s.empty() && (s.back() == '\r' || s.back() == ' ')) s.pop_back();
    return s;
}

// Runs `gh api <args>`; on failure `why` says what to do about it.
bool ghFetch(const std::string& args, std::string& body, std::string& why) {
    std::error_code ec;
    const std::string stamp = std::to_string(std::chrono::steady_clock::now().time_since_epoch().count());
    const fs::path outFile = fs::temp_directory_path(ec) / ("omni-gh-" + stamp + ".out");
    const fs::path errFile = fs::temp_directory_path(ec) / ("omni-gh-" + stamp + ".err");
    std::string command = "gh api " + args + " > \"" + outFile.string() + "\" 2> \"" + errFile.string() + "\"";
#ifdef _WIN32
    command = "\"" + command + "\"";   // cmd /c strips one outer pair of quotes
#endif
    const int rc = exitCodeOf(std::system(command.c_str()));

    auto slurp = [](const fs::path& p) {
        std::ifstream in(p, std::ios::binary);
        std::ostringstream ss;
        ss << in.rdbuf();
        return ss.str();
    };
    const std::string out = slurp(outFile), err = slurp(errFile);
    fs::remove(outFile, ec);
    fs::remove(errFile, ec);

    if (rc == 0) {
        if (out.size() > kMaxDownload) { why = "the download is larger than the 50 MB limit"; return false; }
        body = out;
        return true;
    }
    if (rc == 9009 || rc == 127) {   // cmd.exe / sh: command not found
        why = "If this is a private repository, install the GitHub CLI (https://cli.github.com) and run `gh auth login`.";
    } else if (err.find("gh auth login") != std::string::npos || err.find("GH_TOKEN") != std::string::npos ||
               err.find("authentication") != std::string::npos) {
        why = "The GitHub CLI is installed but not signed in: run `gh auth login`.";
    } else {
        const std::string line = firstLine(err);
        why = "The GitHub CLI could not fetch it either" + (line.empty() ? std::string() : " (" + line + ")") +
              ". Check the repository name and tag, and that your GitHub account can see the repository.";
    }
    return false;
}

// download(), then the GitHub CLI for a private repository (GitHub answers 401/403/404 to anonymous requests for one).
bool fetchUrl(const std::string& url, std::string& body, std::string& error) {
    long status = 0;
    if (download(url, body, error, &status)) return true;
    std::string args;
    if ((status == 401 || status == 403 || status == 404) && ghRequestFor(url, args)) {
        std::string why;
        body.clear();
        if (ghFetch(args, body, why)) { error.clear(); return true; }
        error += "\n  " + why;
    }
    return false;
}

bool gunzip(const std::string& in, std::string& out, std::string& error) {
    z_stream z{};
    if (inflateInit2(&z, 15 + 16) != Z_OK) { error = "cannot start zlib"; return false; }
    z.next_in = reinterpret_cast<Bytef*>(const_cast<char*>(in.data()));
    z.avail_in = static_cast<uInt>(in.size());
    std::vector<char> buf(1 << 16);
    int rc = Z_OK;
    while (rc == Z_OK && out.size() <= kMaxUnpacked) {
        z.next_out = reinterpret_cast<Bytef*>(buf.data());
        z.avail_out = static_cast<uInt>(buf.size());
        rc = inflate(&z, Z_NO_FLUSH);
        out.append(buf.data(), buf.size() - z.avail_out);
    }
    inflateEnd(&z);
    if (out.size() > kMaxUnpacked) { error = "archive is too large when unpacked"; return false; }
    if (rc != Z_STREAM_END) { error = "not a valid .tar.gz file"; return false; }
    return true;
}

// Rejects anything that could leave the package folder or confuse Windows.
bool safeName(const std::string& name) {
    if (name.empty() || name[0] == '/' || name.find_first_of("\\:") != std::string::npos) return false;
    std::stringstream ss(name);
    std::string part;
    while (std::getline(ss, part, '/'))
        if (part.empty() || part == ".." || part == "." || part.back() == '.' || part.back() == ' ') return false;
    return true;
}

// Regular files only: links and devices are skipped.
bool readTar(const std::string& tar, std::map<std::string, std::string>& files, std::string& error) {
    std::string longName;
    for (size_t off = 0; off + 512 <= tar.size();) {
        const char* h = tar.data() + off;
        if (h[0] == '\0') return true;   // end marker
        auto text = [h](size_t at, size_t len) {
            const std::string s(h + at, len);
            return s.substr(0, s.find('\0'));
        };
        size_t size = 0;
        for (char c : text(124, 12)) {
            if (c == ' ') continue;
            if (c < '0' || c > '7') { error = "unsupported tar size field"; return false; }
            size = size * 8 + static_cast<size_t>(c - '0');
        }
        off += 512;
        if (size > tar.size() - off) { error = "truncated tar file"; return false; }
        const std::string data = tar.substr(off, size);
        off += (size + 511) / 512 * 512;

        const char type = h[156];
        if (type == 'L') { longName = data.substr(0, data.find('\0')); continue; }
        if (type == 'x') {   // pax records: "<length> key=value\n"
            for (size_t p = 0; p < data.size();) {
                const size_t space = data.find(' ', p);
                if (space == std::string::npos) break;
                const size_t len = std::strtoul(data.c_str() + p, nullptr, 10);
                if (len <= space - p + 1 || len > data.size() - p) break;
                const std::string record = data.substr(space + 1, p + len - space - 2);
                if (record.rfind("path=", 0) == 0) longName = record.substr(5);
                p += len;
            }
            continue;
        }
        if (type == 'g') continue;

        std::string name = longName.empty() ? text(0, 100) : longName;
        if (longName.empty() && text(257, 5) == "ustar" && h[345] != '\0') name = text(345, 155) + "/" + name;
        longName.clear();
        if (type != '0' && type != '\0') continue;
        if (name.rfind("./", 0) == 0) name.erase(0, 2);
        if (!safeName(name)) { error = "unsafe path in archive: " + name; return false; }
        files[name] = data;
    }
    return true;
}

// GitHub and GitLab wrap everything in one top folder; remove it.
void stripTopFolder(std::map<std::string, std::string>& files) {
    if (files.empty() || files.count("omni.json")) return;
    const std::string& first = files.begin()->first;
    const std::string top = first.substr(0, first.find('/') + 1);
    if (top.empty()) return;
    for (const auto& [name, data] : files)
        if (name.rfind(top, 0) != 0) return;
    std::map<std::string, std::string> out;
    for (auto& [name, data] : files) out[name.substr(top.size())] = std::move(data);
    files.swap(out);
}

bool hidden(const std::string& name) { return name.rfind(".", 0) == 0 || name.find("/.") != std::string::npos; }

} // namespace

fs::path packageStoreDir(const fs::path& projectRoot, const std::string& integrity) {
    const std::string hex = integrity.rfind("sha256-", 0) == 0 ? integrity.substr(7) : integrity;
    const bool ok = hex.size() == 64 && hex.find_first_not_of("0123456789abcdef") == std::string::npos;
    return projectRoot / ".omni" / "packages" / (ok ? hex.substr(0, 32) : std::string("invalid-integrity"));
}

bool treeIntegrity(const fs::path& dir, std::string& out, std::string& error) {
    std::map<std::string, fs::path> files;
    std::error_code ec;
    fs::recursive_directory_iterator it(dir, ec), end;
    for (; !ec && it != end; it.increment(ec)) {
        const std::string name = it->path().lexically_relative(dir).generic_string();
        if (!hidden(name) && it->is_regular_file(ec)) files[name] = it->path();
    }
    if (ec) { error = "cannot list " + dir.string() + ": " + ec.message(); return false; }
    std::string listing;
    for (const auto& [name, file] : files) {
        std::ifstream in(file, std::ios::binary);
        if (!in) { error = "cannot read " + file.string(); return false; }
        std::ostringstream ss;
        ss << in.rdbuf();
        listing += name + '\0' + sha256Hex(ss.str()) + '\n';
    }
    out = "sha256-" + sha256Hex(listing);
    return true;
}

bool unpackPackage(const std::string& gz, const fs::path& projectRoot, std::string& integrity, std::string& error) {
    std::string tar;
    std::map<std::string, std::string> files;
    if (!gunzip(gz, tar, error) || !readTar(tar, files, error)) return false;
    stripTopFolder(files);
    if (!files.count("omni.json")) { error = "the archive has no omni.json at its top level"; return false; }

    std::error_code ec;
    const fs::path temp = projectRoot / ".omni" / "packages" / "partial";
    fs::remove_all(temp, ec);
    for (const auto& [name, data] : files) {
        if (hidden(name)) continue;
        const fs::path target = temp / fs::path(name);
        fs::create_directories(target.parent_path(), ec);
        std::ofstream out(target, std::ios::binary | std::ios::trunc);
        out.write(data.data(), static_cast<std::streamsize>(data.size()));
        out.close();
        if (!out) { error = "cannot write " + target.string(); fs::remove_all(temp, ec); return false; }
    }

    std::string actual;
    if (!treeIntegrity(temp, actual, error)) { fs::remove_all(temp, ec); return false; }
    if (!integrity.empty() && integrity != actual) {
        error = "integrity mismatch\n  expected " + integrity + "\n  got      " + actual;
        fs::remove_all(temp, ec);
        return false;
    }
    integrity = actual;
    const fs::path dest = packageStoreDir(projectRoot, actual);
    fs::remove_all(dest, ec);
    fs::rename(temp, dest, ec);
    if (ec) { error = "cannot create " + dest.string() + ": " + ec.message(); return false; }
    return true;
}

bool httpGet(const std::string& url, std::string& body, std::string& error) { return fetchUrl(url, body, error); }

bool fetchPackage(const std::string& url, const fs::path& projectRoot, std::string& integrity, std::string& error) {
    std::string body;
    return fetchUrl(url, body, error) && unpackPackage(body, projectRoot, integrity, error);
}

} // namespace Omniscript