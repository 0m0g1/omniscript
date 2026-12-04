// k_volatile_var.os - `volatile u32` on a plain variable: the variable's own loads/stores are volatile.
// .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run docs\examples\probes\k_volatile_var.os
include "standard/1/Serial.os";
let VX: volatile u32 = 0;
function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    VX = 5;
    if (VX == 5) { serialWriteln(COM1, "PASS volatile var"); } else { serialWriteln(COM1, "FAIL volatile var"); }
    while (true) { asm("hlt"); }
    return 0;
}
