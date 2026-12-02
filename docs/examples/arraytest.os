// arraytest.os  checks that big global arrays do not overlap each other.
// Same sizes and declaration order as the PS1 core: RAM, BIOS, VRAM (u16), FB, EXEBUF.
// Run:  .\bin\Release-windows-x86_64\Osengine.exe arraytest.os
// main() runs by itself after the top-level statements (OmniScript guide section 1).

module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";

const M32: i64 = 4294967295;

let A: u8[2097152];     // RAM
let B: u8[524288];      // BIOS
let C: u16[524288];     // VRAM
let D: u8[1228800];     // FB
let E: u8[2099200];     // EXEBUF

let HEXD: char* = "0123456789ABCDEF";
let SA: i64 = 0;
let SB: i64 = 0;
let SC: i64 = 0;
let SD: i64 = 0;
let SE: i64 = 0;
let BAD: int = 0;

function printHex(v: i64) => void {
    let s: Str.String;
    for (let i: int = 7; i >= 0; i = i - 1) { s.appendChar(HEXD[((v >> (i * 4)) & 15) as int]); }
    Console.print(s.cstr());
    s.free();
}

function fill8(p: u8*, n: int, seed: int) => void {
    for (let i: int = 0; i < n; i = i + 1) { p[i] = ((i * 7 + seed) & 255) as u8; }
}

function sum8(p: u8*, n: int) => i64 {
    let s: i64 = 0;
    for (let i: int = 0; i < n; i = i + 1) { s = (s * 33 + (p[i] as i64) + 1) & M32; }
    return s;
}

function fill16(seed: int) => void {
    for (let i: int = 0; i < 524288; i = i + 1) { C[i] = ((i * 13 + seed) & 65535) as u16; }
}

function sum16() => i64 {
    let s: i64 = 0;
    for (let i: int = 0; i < 524288; i = i + 1) { s = (s * 33 + (C[i] as i64) + 1) & M32; }
    return s;
}

function check(culprit: char*, victim: char*, got: i64, want: i64) => void {
    if (got != want) {
        BAD = BAD + 1;
        Console.print("OVERLAP: writing ");
        Console.print(culprit);
        Console.print(" changed ");
        Console.print(victim);
        Console.print("\n");
    }
}

// skip = index (0..4) of the array that was just rewritten; the others must be unchanged
function verify(culprit: char*, skip: int) => void {
    if (skip != 0) { check(culprit, "A (RAM u8)", sum8(A, 2097152), SA); }
    if (skip != 1) { check(culprit, "B (BIOS u8)", sum8(B, 524288), SB); }
    if (skip != 2) { check(culprit, "C (VRAM u16)", sum16(), SC); }
    if (skip != 3) { check(culprit, "D (FB u8)", sum8(D, 1228800), SD); }
    if (skip != 4) { check(culprit, "E (EXEBUF u8)", sum8(E, 2099200), SE); }
}

function main() => void {
    fill8(A, 2097152, 1);
    fill8(B, 524288, 2);
    fill16(3);
    fill8(D, 1228800, 4);
    fill8(E, 2099200, 5);
    SA = sum8(A, 2097152);
    SB = sum8(B, 524288);
    SC = sum16();
    SD = sum8(D, 1228800);
    SE = sum8(E, 2099200);

    // rewrite each array completely, then check that the other four did not change
    fill8(A, 2097152, 101);
    verify("A", 0);
    fill8(A, 2097152, 1);

    fill8(B, 524288, 102);
    verify("B", 1);
    fill8(B, 524288, 2);

    fill16(103);
    verify("C", 2);
    fill16(3);

    fill8(D, 1228800, 104);
    verify("D", 3);
    fill8(D, 1228800, 4);

    fill8(E, 2099200, 105);
    verify("E", 4);
    fill8(E, 2099200, 5);

    // the exact gpuFrame pattern: only the first 307200 bytes of D, 4 bytes at a time
    for (let o: int = 0; o < 307200; o = o + 4) {
        D[o] = 255 as u8;
        D[o + 1] = 0 as u8;
        D[o + 2] = 255 as u8;
        D[o + 3] = 255 as u8;
    }
    check("D (first 307200 bytes)", "C (VRAM u16)", sum16(), SC);

    // last element of the u16 array must read back
    C[524287] = 43981 as u16;
    if ((C[524287] as i64) != 43981) { BAD = BAD + 1; Console.println("u16 last element does not read back"); }

    if (BAD == 0) { Console.println("arraytest: OK, no overlap found"); }
    else { Console.print("arraytest: FAILED, problems: "); printHex(BAD as i64); Console.print("\n"); }
}
