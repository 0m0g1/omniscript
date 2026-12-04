// k_probe.os - checks the bare-metal features the syntax guide still marks [?] (section 12e / 14).
// Run from the repo root:
//   .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run docs\examples\probes\k_probe.os
// Result: one "PASS name" / "FAIL name" line per test on the serial console, then "k_probe: done".
// A compile error instead of a result means that feature does not compile yet: send the full error.
// If QEMU resets or hangs after "idt: int3", the interrupt test crashed (send the lines before it).

include "standard/1/Serial.os";

// ---- intrinsics (lowered in IRGeneratorCodegen.cpp; must be declared before use) ----
intrinsic fn volatile_load_u32(p: u32*) => u32;
intrinsic fn volatile_store_u32(p: u32*, v: u32) => void;

// ---- types and globals (declared before every use) ----
packed struct Idtr {
    limit: u16;
    base: u64;
}
static_assert(sizeof(Idtr) == 10, "Idtr must be 10 bytes");

let PAGE: u8[4096] align(4096);
let MYIDT: u64[512] align(16);
let VBUF: u32[4];
let OLDR: Idtr;
let NEWR: Idtr;
let BP_HIT: int = 0;
let FAILS: int = 0;

// ---- helpers ----
function a8(p: u8*) => u64 { return p as u64; }
function a32(p: u32*) => u64 { return p as u64; }
function a64(p: u64*) => u64 { return p as u64; }
function aIdtr(p: Idtr*) => u64 { return p as u64; }

function check(name: char*, ok: bool) => void {
    if (ok) {
        serialWrite(COM1, "PASS ");
    } else {
        serialWrite(COM1, "FAIL ");
        FAILS = FAILS + 1;
    }
    serialWriteln(COM1, name);
}

// ---- features under test ----
naked function nkRet() {
    asm("ret");
}

interrupt function bpHandler(frame: void*) {
    BP_HIT = BP_HIT + 1;
}

// Never triggered (a software `int` pushes no error code); only checks that it compiles and its address can be taken.
interrupt function gpHandler(frame: void*, code: u64) {
    BP_HIT = BP_HIT + 100;
}

function testAlign() => void {
    check("align global 4096", (a8(PAGE) & 4095) == 0);
    check("align global 16 (u64 array)", (a64(MYIDT) & 15) == 0);
    let buf: u8[64] align(64);
    buf[0] = 1 as u8;
    check("align local 64", (a8(buf) & 63) == 0 && (buf[0] as int) == 1);
}

function testVolatile() => void {
    // Intrinsics on a plain pointer.
    let p: u32* = VBUF;
    volatile_store_u32(p, 9);
    check("volatile_store/load_u32", volatile_load_u32(p) == 9 && VBUF[0] == 9);

    // `volatile T*` is only valid on pointer types (a plain `volatile u32` variable is a type error).
    // Loads and stores through it are emitted volatile.
    let vp: volatile u32* = VBUF;
    vp[1] = 5;
    check("volatile u32* index store/load", vp[1] == 5 && VBUF[1] == 5);
}

function testPacked() => void {
    check("packed sizeof == 10", sizeof(Idtr) == 10);
    check("offsetof(Idtr, base) == 2", offsetof(Idtr, base) == 2);
}

function testNaked() => void {
    nkRet();
    check("naked function call returns", true);
}

// Copies the firmware IDT, points vector 3 (breakpoint) at bpHandler, loads it, runs int3, restores the old IDT.
function testInterrupt() => void {
    let h: u64 = bpHandler as u64;
    let g: u64 = gpHandler as u64;
    check("interrupt fn address (isr as u64)", h != 0 && g != 0);

    asm("sidt [rax]" : : "{rax}"(aIdtr(&OLDR)));
    let n: int = ((OLDR.limit as int) + 1) / 8;
    if (n > 512) { n = 512; }
    let src: u64* = OLDR.base as u64*;
    let i: int = 0;
    while (i < n) {
        MYIDT[i] = src[i];
        i = i + 1;
    }
    let cs: u16 = asm("mov ax, cs" : "={ax}"(u16));
    let lo: u64 = (h & 0xFFFF) | ((cs as u64) << 16) | ((0x8E as u64) << 40) | (((h >> 16) & 0xFFFF) << 48);
    MYIDT[6] = lo;            // vector 3 = entries 6, 7 (16 bytes each)
    MYIDT[7] = h >> 32;
    NEWR.limit = OLDR.limit;
    NEWR.base = a64(MYIDT);
    asm("lidt [rax]" : : "{rax}"(aIdtr(&NEWR)));
    serialWriteln(COM1, "idt: int3");
    asm("int3");
    asm("lidt [rax]" : : "{rax}"(aIdtr(&OLDR)));
    check("interrupt function handles int3 and returns", BP_HIT == 1);
}

function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    serialWriteln(COM1, "k_probe: start");
    testAlign();
    testVolatile();
    testPacked();
    testNaked();
    testInterrupt();
    serialWrite(COM1, "k_probe: done, fails=");
    serialWriteDec(COM1, FAILS as u64);
    serialWriteln(COM1, "");
    while (true) {
        asm("hlt");
    }
    return 0;
}
