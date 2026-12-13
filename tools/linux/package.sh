#!/usr/bin/env bash
# Makes dist/omniscript-<version>-linux-x86_64.tar.gz from a finished tools/linux/build.sh.
#   tools/linux/package.sh 0.0.1
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
VERSION=${1:?usage: tools/linux/package.sh <version>}
ENGINE=$ROOT/bin/linux/os
[ -x "$ENGINE" ] || { echo "build first: tools/linux/build.sh"; exit 1; }

NAME=omniscript-$VERSION-linux-x86_64
OUT=$(mktemp -d)/$NAME          # a new staging folder each time
mkdir -p "$OUT/lib" "$ROOT/dist"

cp "$ENGINE" "$OUT/os"
cp -r "$ROOT/standard" "$ROOT/examples" "$OUT/"
cp "$ROOT/LICENSE" "$ROOT/README.md" "$ROOT/THIRD_PARTY.md" "$ROOT/CHANGELOG.md" "$OUT/"
for so in stb/bin/libstb.so lunasvg/bin/liblunasvg.so webp/bin/libomwebp.so; do
    mkdir -p "$OUT/dependencies/$(dirname "$so")"
    cp "$ROOT/dependencies/$so" "$OUT/dependencies/$so"
done

# LLVM and what it needs, taken from wherever the engine resolves them now (not the system's own copies).
ldd "$ENGINE" | awk '$2 == "=>" && $3 !~ /^\/(usr\/)?lib/ { print $1, $3 }' | while read -r name path; do
    cp -L "$path" "$OUT/lib/$name"
done
compgen -G "$OUT/lib/libLLVM*" >/dev/null || { echo "libLLVM was not collected"; exit 1; }

tar -czf "$ROOT/dist/$NAME.tar.gz" -C "$(dirname "$OUT")" "$NAME"
ls -lh "$ROOT/dist/$NAME.tar.gz"
