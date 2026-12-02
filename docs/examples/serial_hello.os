// UEFI smoke test for Serial.os.
//   os --target uefi --make -o serial_hello.efi --entry efi_main --run serial_hello.os
// (options before the file; --run boots it in QEMU. Output appears on QEMU's serial port.)
include "standard/1/Serial.os";

function efi_main(image: void*, systab: void*) => u64 {
    if (serialInit(COM1)) {
        serialWriteln(COM1, "Hello from OmniScript over COM1");
        serialWrite(COM1, "decimal: ");
        serialWriteDec(COM1, 12345 as u64);
        serialWrite(COM1, "\nhex: ");
        serialWriteHex(COM1, 0xDEADBEEF as u64);
        serialWrite(COM1, "\n");
    }
    while (true) {
        asm("hlt");
    }
    return 0;
}
