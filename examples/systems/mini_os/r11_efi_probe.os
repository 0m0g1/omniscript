// examples\systems\mini_os\r11_efi_probe.os
// R11 check for a custom UEFI entry: do non-constant global initialisers run before efi_main?
//   .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run examples\systems\mini_os\r11_efi_probe.os
// Expected on COM1 once the entry calls __top_level__: G = 42, H = 7. Reading 0 means R11 is still present.
include "standard/1/Serial.os";

const BASE: int = 40;
let G: i64 = BASE + 2;

function mk() => i64 {
    return 7;
}
let H: i64 = mk();

function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    serialWrite(COM1, "G (want 42): ");
    serialWriteDec(COM1, G as u64);
    serialWrite(COM1, "\n");
    serialWrite(COM1, "H (want 7): ");
    serialWriteDec(COM1, H as u64);
    serialWrite(COM1, "\n");
    while (true) {
        asm("hlt");
    }
    return 0;
}
