# OmniScript

One language, one toolchain, from a script to bare metal.

- **Script-like:** `os file.os` runs through the JIT. No build system needed.
- **Native:** `os file.os --make -o out.exe` builds ahead of time through LLVM.
  Targets: windows, linux, macos, android, ios, wasm, uefi.
- **C interop:** import a C or C++ header and call the library directly. The standard library is built this way over sqlite, libcurl, Vulkan, OpenGL, GLFW, OpenAL, OpenSSL, ffmpeg and others.
- **Bare metal:** freestanding UEFI apps, inline `asm`, `interrupt`/`naked` functions, `packed`, `align`, `volatile`.
- **Packages:** `os i github:user/repo` adds a library. GitHub tags are the registry.

The syntax is close to TypeScript with C-like semantics: explicit types, pointers, manual memory with `defer`, `arena` and destructors.

> **Status: 0.1.0 preview.** The syntax is frozen (new features and fixes only, no breaking changes), but the compiler is in beta. Windows is the primary tested platform. See [Known issues](#known-issues) before depending on it.

## Hello world

```
module Console = import "standard/1/Console.os";

function main() => int {
    Console.println("Hello, OmniScript");
    return 0;
}
```

```
os hello.os
```

## Install

TODO: download link or build steps, and how to put `os` on your PATH.
Check it works with `os --version`.

## Quick tour

Run, watch, and build:

```
os file.os                      # run (JIT)
os file.os --watch              # restart on change; use for servers
os file.os --make -o out.exe    # native build (-O 0..3)
os file.os --target linux --make -o out
```

Use a C library by importing its header:

```
extern "lib.h", "lib.dll" { }
```

Use a package, or publish your own:

```
os pkg init app
os i github:alice/json
```

```
module Json = import "json";
```

## Documentation

All guides live in [`docs/`](docs/) (TODO: confirm paths).

| If you want to... | Read |
|---|---|
| Learn the language (also written for AI assistants) | [`OMNISCRIPT_SYNTAX_GUIDE.md`](docs/OMNISCRIPT_SYNTAX_GUIDE.md) |
| Use or publish packages | [`PACKAGES.md`](docs/PACKAGES.md) |
| Draw, build GUIs or terminal UIs | [`OMNISCRIPT_UI_CANVAS_GUIDE.md`](docs/OMNISCRIPT_UI_CANVAS_GUIDE.md) |
| Use interfaces and `can as` | [`OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md`](docs/OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md) |
| See known bugs and limits | [`OMNISCRIPT_BUGS_AND_LIMITATIONS.md`](docs/OMNISCRIPT_BUGS_AND_LIMITATIONS.md) |
| See what is unverified | [`OMNISCRIPT_OPEN_PROBES.md`](docs/OMNISCRIPT_OPEN_PROBES.md) |
| See what changed | [`CHANGELOG.md`](CHANGELOG.md) |

Looking up the standard library: you don't need to memorise it. Ask the engine:

```
os --doc-show standard/1/Console.os
os --doc-search standard/1/std.os <name>
```

### Using an AI assistant

The syntax guide is written so an AI can follow it. Give your assistant `OMNISCRIPT_SYNTAX_GUIDE.md` and tell it to write complete, runnable `.os` files. It should ask you for `--doc-show` output instead of guessing a module's API.

## Editor support

A VS Code extension provides a language server, formatter and debugger (hover, completion, go to definition, rename, outline). See section 17 of the syntax guide for installation.

## Examples

Runnable examples are in [`docs/examples/`](docs/examples/), including a Game Boy core and a benchmark suite (`docs/examples/bench/`).

## Known issues

Honest list, so nothing surprises you:

- **`safe` blocks are partial.** Only some static checks exist. Do not treat `safe` code as memory-safe.
- **`try`/`catch` is experimental.**
- **Narrowing warns but wraps:** out-of-range literals and implicit narrowing produce a warning and still wrap.
- **`.value` on an empty `T?` returns 0 silently.**
- **Not built yet:** traits, interface inheritance and generics, smart pointer library types, untyped lambda parameters, runtime bounds/null/overflow checks.
- **Packages:** no solver across packages, no registry beyond GitHub tags, `devDependencies` are read but not resolved.
- **Platforms:** JIT needs host OS = target OS. Windows is the primary tested platform; Linux and macOS are less tested (TODO: update once verified).

Full lists: `OMNISCRIPT_BUGS_AND_LIMITATIONS.md` and section 16 of the syntax guide.

## Performance

TODO: add the benchmark setup (machine, OS, compiler versions, flags) next to any figure, and link `docs/examples/bench/` so people can reproduce it. Without the setup, don't quote numbers.

## Contributing

Bug reports are welcome. When reporting a compiler bug, please include a minimal repro, the exact command you ran, and the full engine output. TODO: add the issue tracker link.

## License

OmniScript is free and open source: you may use, modify, copy and redistribute it, with attribution appreciated but not required.
TODO: add a `LICENSE` file (MIT-0 or Unlicense match this) and a `THIRD_PARTY.md` listing the bundled dependencies and their licenses.
