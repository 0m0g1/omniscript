#!/usr/bin/env bash
# One command Linux build (tested on Ubuntu 24.04 x86_64, g++ 13). See docs/guide/BUILD_LINUX.md.
#   tools/linux/build.sh            build everything
#   JOBS=4 tools/linux/build.sh     parallel compiles (each needs about 1.5 GB of RAM; default 2)
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CACHE=${OMNISCRIPT_CACHE:-$HOME/.cache/omniscript}
LLVM_ROOT=${LLVM_ROOT:-$CACHE/llvm-23.1.7}
JOBS=${JOBS:-2}

for tool in g++ make curl unzip zstd git; do
    command -v "$tool" >/dev/null || { echo "missing '$tool' - install the packages in docs/guide/BUILD_LINUX.md"; exit 1; }
done

# 1. LLVM 23 (prebuilt, from conda-forge; no conda needed). Downloads are kept, so a rerun reuses them.
if [ ! -f "$LLVM_ROOT/.complete" ]; then
    for pkg in llvmdev-23.1.7-hff5219a_0 libllvm23-23.1.7-h1f54d52_0 libxml2-16-2.15.4-h8e18bcb_2 \
               icu-79.1-py314hb486520_0 zstd-1.6.0-h5c3369b_0 libzlib-1.3.2-hc0fcb76_4 \
               libiconv-1.18-h0cb94f2_3 liblzma-5.8.5-h7cc23a3_0 libstdcxx-16.2.0-h934c35e_8 \
               libgcc-16.2.0-ha9f2e26_8; do
        dir=$CACHE/packages/$pkg
        mkdir -p "$dir" "$LLVM_ROOT"
        echo "fetching $pkg"
        [ -f "$dir/$pkg.conda" ] || { curl -fL --retry 3 -o "$dir/part" "https://conda.anaconda.org/conda-forge/linux-64/$pkg.conda"; mv "$dir/part" "$dir/$pkg.conda"; }
        unzip -qo "$dir/$pkg.conda" -d "$dir"
        tar --zstd -xf "$dir"/pkg-*.tar.zst -C "$LLVM_ROOT"
    done
    touch "$LLVM_ROOT/.complete"
fi

# 2. Helper libraries used by the standard library
bash "$ROOT/tools/linux/build-deps.sh"

# 3. The engine
make -C "$ROOT" -f tools/linux/engine.mk -j"$JOBS" LLVM_ROOT="$LLVM_ROOT"

# The engine finds standard/ and dependencies/ next to its own executable.
ln -sfn "$ROOT/standard" "$ROOT/bin/linux/standard"
ln -sfn "$ROOT/dependencies" "$ROOT/bin/linux/dependencies"
echo "built $ROOT/bin/linux/os"
