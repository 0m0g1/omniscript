# Building OmniScript on Linux

Tested on Ubuntu 24.04, x86_64, g++ 13. Other distributions need the equivalent packages and are untested.

## 1. Install packages

```bash
sudo apt-get update
sudo apt-get install -y build-essential git curl unzip zstd \
    libcurl4-openssl-dev libxml2-dev libquadmath0 \
    libglfw3-dev libgl-dev libvulkan1 libshaderc1 libwebp-dev
```

## 2. Build

```bash
git clone https://github.com/0m0g1/omniscript.git
cd omniscript
tools/linux/build.sh
```

The script downloads LLVM 23 into `~/.cache/omniscript` (set `OMNISCRIPT_CACHE` to change it), builds the
helper libraries (`libstb.so`, `liblunasvg.so`, `libomwebp.so`) and then the engine at `bin/linux/os`.
Each compile job needs about 1.5 GB of RAM; the default is 2 jobs (`JOBS=4 tools/linux/build.sh`).

## 3. Run and export

```bash
bin/linux/os examples/graphics/tasks.os                        # run
mkdir -p dist
bin/linux/os --make -o dist/tasks examples/graphics/tasks.os   # export (options go before the .os file)
```

Ship the whole `dist/` folder: the program loads the `.so` files beside it. The other machine also needs:

```bash
sudo apt-get install -y libglfw3 libgl1 libvulkan1 libshaderc1 libwebp7
```

## Limits

- The engine binary points at the LLVM folder it was built with, so it is not yet a portable download.
- Linux bindings exist for console, environment/directory and time only. Threads, networking, audio,
  SQLite, TLS, curl, FFmpeg and modules that declare Windows functions themselves (`Process`, `Bench`)
  are not ported.
- Canvas was checked with the OpenGL backend under a virtual X display (software GL), not on real hardware,
  Wayland or the Vulkan backend.
