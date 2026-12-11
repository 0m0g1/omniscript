// Milestone 2: find the UEFI Graphics Output Protocol and paint the framebuffer.
//   .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run examples\systems\mini_os\m1_gop.os
// Serial log appears in the console; the QEMU window should show coloured bars.
//
// Table layouts are read as u64 slots (index = byte offset / 8) so no struct-with-function-field is needed:
//   EFI_SYSTEM_TABLE  : BootServices at byte 96  -> slot 12
//   EFI_BOOT_SERVICES : LocateProtocol at byte 320 -> slot 40
//   GOP protocol      : Mode pointer at byte 24  -> slot 3
//   GOP mode          : slot 1 = Info*, slot 3 = FrameBufferBase
//   GOP mode info     : u32 slots: 1 = width, 2 = height, 3 = pixel format, 8 = pixels per scan line
include "standard/1/Serial.os";

function fillRect(fb: u32*, pitch: u64, x0: u64, y0: u64, w: u64, h: u64, color: u32) => void {
    let y: u64 = 0;
    while (y < h) {
        let x: u64 = 0;
        while (x < w) {
            fb[(y0 + y) * pitch + (x0 + x)] = color;
            x = x + 1;
        }
        y = y + 1;
    }
}

function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    serialWriteln(COM1, "m1: start");

    let st: u64* = systab as u64*;
    let bs: u64* = st[12] as u64*;
    let locAddr: u64 = bs[40];
    serialWrite(COM1, "LocateProtocol at ");
    serialWriteHex(COM1, locAddr);
    serialWrite(COM1, "\n");

    // EFI_GRAPHICS_OUTPUT_PROTOCOL_GUID 9042a9de-23dc-4a38-96fb-7aded080516a
    let guid: u8[16];
    guid[0] = 0xde; guid[1] = 0xa9; guid[2] = 0x42; guid[3] = 0x90;
    guid[4] = 0xdc; guid[5] = 0x23;
    guid[6] = 0x38; guid[7] = 0x4a;
    guid[8] = 0x96; guid[9] = 0xfb; guid[10] = 0x7a; guid[11] = 0xde;
    guid[12] = 0xd0; guid[13] = 0x80; guid[14] = 0x51; guid[15] = 0x6a;

    let locate: fn(void*, void*, void*) => u64 = locAddr as fn(void*, void*, void*) => u64;
    let gop: u64 = 0;
    let status: u64 = locate((&guid[0]) as void*, nullptr, (&gop) as void*);
    serialWrite(COM1, "LocateProtocol status ");
    serialWriteHex(COM1, status);
    serialWrite(COM1, "\n");
    if (status != 0) {
        serialWriteln(COM1, "m1: no GOP, halting");
        while (true) { asm("hlt"); }
    }

    let gp: u64* = gop as u64*;
    let mode: u64* = gp[3] as u64*;
    let info: u32* = mode[1] as u32*;
    let base: u64 = mode[3];
    let width: u64 = info[1] as u64;
    let height: u64 = info[2] as u64;
    let pitch: u64 = info[8] as u64;
    serialWrite(COM1, "framebuffer ");
    serialWriteHex(COM1, base);
    serialWrite(COM1, "  ");
    serialWriteDec(COM1, width);
    serialWrite(COM1, "x");
    serialWriteDec(COM1, height);
    serialWrite(COM1, " pitch ");
    serialWriteDec(COM1, pitch);
    serialWrite(COM1, " format ");
    serialWriteDec(COM1, info[3] as u64);
    serialWrite(COM1, "\n");

    let fb: u32* = base as u32*;
    fillRect(fb, pitch, 0, 0, width, height, 0x00202020);                 // dark grey background
    fillRect(fb, pitch, 50, 50, 200, 120, 0x00FF0000);                    // red
    fillRect(fb, pitch, 300, 50, 200, 120, 0x0000FF00);                   // green
    fillRect(fb, pitch, 550, 50, 200, 120, 0x000000FF);                   // blue
    serialWriteln(COM1, "m1: painted");

    while (true) {
        asm("hlt");
    }
    return 0;
}
