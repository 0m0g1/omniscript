// ps2.os - M10: ExitBootServices, then PS/2 keyboard + mouse through I/O ports. STUB.
// Needs outb/inb from standard/1/Serial.os (main.os already includes it first).
//
// HOW TO EXPAND (M10):
//  1. Finish ALL file loads first (after ExitBootServices the firmware file system is gone).
//  2. uefiExitBootServices() in uefi.os: GetMemoryMap (BS slot 7) into a big buffer, remember MapKey,
//     then ExitBootServices (slot 29) with (imageHandle, mapKey). If it fails, call GetMemoryMap again and retry.
//     After success: no more firmware calls (no Stall, no ConIn, no AllocatePages). Keep drawing into the GOP framebuffer.
//  3. Keyboard: status port 0x64 (bit 0 = output buffer full), data port 0x60. Scancode set 1: bit 7 set = key release.
//     Push EV_KEY events with a down/up flag (extend config.os with EV_KEYUP) so emulators get real held-key state.
//  4. Mouse: enable with 0xA8 then 0xD4/0xF4 on port 0x64/0x60; packets are 3 bytes (buttons, dX, dY).
//     Status bit 5 tells mouse bytes from keyboard bytes.
//  5. Replace the busy Stall with a counted loop (or the PIT) for frame pacing.

const PS2_DATA: int = 0x60;
const PS2_CMD: int = 0x64;

function ps2Status() => int {
    return 0;       // 0 = PS/2 not active (firmware services still own the keyboard and mouse)
}
