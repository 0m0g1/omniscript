// k_volatile_ptr.os - `volatile T*` pointer types (the qualifier is only valid on pointers).
// Fixed 2026-12-03: Parser::parseType passes a leading `volatile` on and resolveType sets PointerType::isVolatile.
// A plain `volatile u32` variable is a type error by design; see k_volatile_var.os for that form.
// .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run docs\examples\probes\k_volatile_ptr.os
include "standard/1/Serial.os";
let BUF: u32[4];
function a32(p: u32*) => u64 { return p as u64; }
function vw(p: volatile u32*, v: u32) => void { p[0] = v; }
function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    let q: volatile u32* = a32(BUF) as volatile u32*;
    q[1] = 7;
    if (q[1] == 7 && BUF[1] == 7) { serialWriteln(COM1, "PASS volatile pointer"); } else { serialWriteln(COM1, "FAIL volatile pointer"); }
    let plain: u32* = BUF;
    vw(plain, 11);
    if (BUF[0] == 11) { serialWriteln(COM1, "PASS plain -> volatile param"); } else { serialWriteln(COM1, "FAIL plain -> volatile param"); }
    serialWriteln(COM1, "k_volatile_ptr: done");
    while (true) { asm("hlt"); }
    return 0;
}
