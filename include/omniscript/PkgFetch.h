// include/omniscript/PkgFetch.h
#pragma once
#include <filesystem>
#include <string>

namespace Omniscript {

// Where a downloaded package lives: <project>/.omni/packages/<first 32 hex digits of its hash>.
std::filesystem::path packageStoreDir(const std::filesystem::path& projectRoot, const std::string& integrity);

// Hash of every file in an unpacked package (relative path + raw bytes, sorted; dot-names skipped).
bool treeIntegrity(const std::filesystem::path& dir, std::string& out, std::string& error);

// Unpacks a .tar.gz into the project's store. A non-empty `integrity` must match; an empty one is filled in.
bool unpackPackage(const std::string& gz, const std::filesystem::path& projectRoot,
                   std::string& integrity, std::string& error);

// Fetches an https url into memory.
bool httpGet(const std::string& url, std::string& body, std::string& error);

// Downloads an https .tar.gz and unpacks it with unpackPackage.
bool fetchPackage(const std::string& url, const std::filesystem::path& projectRoot,
                  std::string& integrity, std::string& error);

} // namespace Omniscript