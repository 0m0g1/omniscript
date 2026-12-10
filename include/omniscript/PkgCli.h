// include/omniscript/PkgCli.h
#pragma once

namespace Omniscript {

// `os pkg <command> ...` (argv[1] == "pkg"). Returns the process exit code: 0 ok, 1 failure, 2 bad usage.
// Commands: init, add, remove, tree, install. Plain C++ (std::filesystem): no .os code, no network.
int runPkgCli(int argc, char* argv[]);

} // namespace Omniscript