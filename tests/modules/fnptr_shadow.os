// tests/modules/fnptr_shadow.os
// EXPECT: hit as void* picked 2 (2 = local, 1 = imported)
// Bug: prints 1. Reproduced on the Android work; the local `hit` has two parameters, the imported one has one.
module L = import "fnptr_shadow_mod.os";
module Io = import "standard/1/c/console.os";

function hit(a: void*, b: void*) => int { return 2; }

function main() => int {
    let p: void* = hit as void*;
    let f: fn(void*, void*) => int = p as fn(void*, void*) => int;
    Io.printf("hit as void* picked %d (2 = local, 1 = imported)\n", f(nullptr, nullptr));
    return 0;
}
