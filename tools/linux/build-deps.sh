#!/usr/bin/env bash
# Builds the native helper libraries the standard library loads on Linux:
#   dependencies/stb/bin/libstb.so         (images, fonts)
#   dependencies/lunasvg/bin/liblunasvg.so (SVG)
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p dependencies/stb/bin dependencies/lunasvg/bin
gcc -O2 -shared -fPIC -fvisibility=hidden -Wl,-soname,libstb.so -o dependencies/stb/bin/libstb.so \
    dependencies/stb/src/stb_impl.c -Idependencies/stb/include -lm

cd dependencies/lunasvg
L=src/lunasvg
# The lunasvg sources are not in this repository; fetch them once.
if [ ! -f "$L/include/lunasvg.h" ]; then
    rev=470e78e2953dcf0d4b46322d64eed6ca84156fec
    git init -q "$L"
    git -C "$L" fetch -q --depth 1 https://github.com/sammycage/lunasvg.git $rev
    git -C "$L" checkout -q FETCH_HEAD
fi
P=$L/plutovg
obj=$(mktemp -d)
DEFS="-DLUNASVG_BUILD_STATIC -DPLUTOVG_BUILD_STATIC -O2 -fPIC"
INC="-I$L/include -I$L/source -I$P/include -I$P/source"
for f in "$P"/source/*.c; do gcc $DEFS $INC -c "$f" -o "$obj/pv_$(basename "$f" .c).o"; done
for f in "$L"/source/*.cpp src/svg_impl.cpp; do g++ -std=c++17 $DEFS $INC -c "$f" -o "$obj/$(basename "$f" .cpp).o"; done
g++ -shared -Wl,-soname,liblunasvg.so -o bin/liblunasvg.so "$obj"/*.o -lm
rm -rf "$obj"

cd ../webp
mkdir -p bin
gcc -O2 -shared -fPIC -Wl,-soname,libomwebp.so -o bin/libomwebp.so src/webp_impl.c -lwebp
echo "built libstb.so, liblunasvg.so and libomwebp.so"
