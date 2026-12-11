// examples\systems\mini_os\m3_input.os
// Milestone 4: keyboard input (UEFI ConIn polling) echoed into the window, on top of the M3 bitmap font.
//   .\bin\Release-windows-x86_64\Osengine.exe --target uefi --run examples\systems\mini_os\m3_input.os
// Glyphs are 5x7 (cell 6x8). Rows are packed 4 bytes per u32 (rows 0-3 in FONT_HI, rows 4-7 in FONT_LO);
// in each byte bit 6 is the leftmost pixel. Lower-case letters draw as upper-case.
// The font tables are zero-initialised globals filled by fontInit() (no non-constant global initialisers).
include "standard/1/Serial.os";

let FONT_HI: u32[128];
let FONT_LO: u32[128];

function setGlyph(code: int, hi: u32, lo: u32) => void {
    FONT_HI[code] = hi;
    FONT_LO[code] = lo;
}

function fontInit() => void {
    setGlyph(32, 0x00000000 as u32, 0x00000000 as u32);   // space
    setGlyph(48, 0x38444C54 as u32, 0x64443800 as u32);   // 0
    setGlyph(49, 0x10301010 as u32, 0x10103800 as u32);   // 1
    setGlyph(50, 0x38440408 as u32, 0x10207C00 as u32);   // 2
    setGlyph(51, 0x78040438 as u32, 0x04047800 as u32);   // 3
    setGlyph(52, 0x08182848 as u32, 0x7C080800 as u32);   // 4
    setGlyph(53, 0x7C407804 as u32, 0x04443800 as u32);   // 5
    setGlyph(54, 0x18204078 as u32, 0x44443800 as u32);   // 6
    setGlyph(55, 0x7C040810 as u32, 0x20202000 as u32);   // 7
    setGlyph(56, 0x38444438 as u32, 0x44443800 as u32);   // 8
    setGlyph(57, 0x3844443C as u32, 0x04083000 as u32);   // 9
    setGlyph(65, 0x3844447C as u32, 0x44444400 as u32);   // A
    setGlyph(66, 0x78444478 as u32, 0x44447800 as u32);   // B
    setGlyph(67, 0x38444040 as u32, 0x40443800 as u32);   // C
    setGlyph(68, 0x78444444 as u32, 0x44447800 as u32);   // D
    setGlyph(69, 0x7C404078 as u32, 0x40407C00 as u32);   // E
    setGlyph(70, 0x7C404078 as u32, 0x40404000 as u32);   // F
    setGlyph(71, 0x3844405C as u32, 0x44443C00 as u32);   // G
    setGlyph(72, 0x4444447C as u32, 0x44444400 as u32);   // H
    setGlyph(73, 0x38101010 as u32, 0x10103800 as u32);   // I
    setGlyph(74, 0x1C080808 as u32, 0x08483000 as u32);   // J
    setGlyph(75, 0x44485060 as u32, 0x50484400 as u32);   // K
    setGlyph(76, 0x40404040 as u32, 0x40407C00 as u32);   // L
    setGlyph(77, 0x446C5454 as u32, 0x44444400 as u32);   // M
    setGlyph(78, 0x4464544C as u32, 0x44444400 as u32);   // N
    setGlyph(79, 0x38444444 as u32, 0x44443800 as u32);   // O
    setGlyph(80, 0x78444478 as u32, 0x40404000 as u32);   // P
    setGlyph(81, 0x38444444 as u32, 0x54483400 as u32);   // Q
    setGlyph(82, 0x78444478 as u32, 0x50484400 as u32);   // R
    setGlyph(83, 0x3C404038 as u32, 0x04047800 as u32);   // S
    setGlyph(84, 0x7C101010 as u32, 0x10101000 as u32);   // T
    setGlyph(85, 0x44444444 as u32, 0x44443800 as u32);   // U
    setGlyph(86, 0x44444444 as u32, 0x44281000 as u32);   // V
    setGlyph(87, 0x44444454 as u32, 0x54542800 as u32);   // W
    setGlyph(88, 0x44442810 as u32, 0x28444400 as u32);   // X
    setGlyph(89, 0x44442810 as u32, 0x10101000 as u32);   // Y
    setGlyph(90, 0x7C040810 as u32, 0x20407C00 as u32);   // Z
    setGlyph(58, 0x00101000 as u32, 0x10100000 as u32);   // :
    setGlyph(46, 0x00000000 as u32, 0x00181800 as u32);   // .
    setGlyph(45, 0x0000007C as u32, 0x00000000 as u32);   // -
    setGlyph(33, 0x10101010 as u32, 0x10001000 as u32);   // !
    setGlyph(62, 0x20100804 as u32, 0x08102000 as u32);   // >
    setGlyph(95, 0x00000000 as u32, 0x00007C00 as u32);   // _
    setGlyph(47, 0x04080810 as u32, 0x20204000 as u32);   // /
}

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

function drawChar(fb: u32*, pitch: u64, x0: u64, y0: u64, code: int, color: u32, scale: u64) => void {
    let c: int = code;
    if (c >= 97 && c <= 122) {
        c = c - 32;
    }
    if (c < 0 || c > 127) {
        return;
    }
    let hi: u32 = FONT_HI[c];
    let lo: u32 = FONT_LO[c];
    let row: int = 0;
    while (row < 7) {
        let bits: u32 = 0;
        if (row < 4) {
            let shHi: u32 = (24 - row * 8) as u32;
            bits = (hi >> shHi) & 0xFF;
        } else {
            let shLo: u32 = (24 - (row - 4) * 8) as u32;
            bits = (lo >> shLo) & 0xFF;
        }
        let col: int = 0;
        while (col < 5) {
            let shCol: u32 = (6 - col) as u32;
            if (((bits >> shCol) & 1) != 0) {
                fillRect(fb, pitch, x0 + (col as u64) * scale, y0 + (row as u64) * scale, scale, scale, color);
            }
            col = col + 1;
        }
        row = row + 1;
    }
}

function drawText(fb: u32*, pitch: u64, x0: u64, y0: u64, text: char*, color: u32, scale: u64) => void {
    let i: int = 0;
    let c: int = (text[i] as u8) as int;
    let x: u64 = x0;
    while (c != 0) {
        drawChar(fb, pitch, x, y0, c, color, scale);
        x = x + 6 * scale;
        i = i + 1;
        c = (text[i] as u8) as int;
    }
}

function drawDec(fb: u32*, pitch: u64, x0: u64, y0: u64, value: u64, color: u32, scale: u64) => void {
    if (value == 0) {
        drawChar(fb, pitch, x0, y0, 48, color, scale);
        return;
    }
    let digits: u8[20];
    let count: int = 0;
    let n: u64 = value;
    while (n != 0) {
        let d: u64 = n % 10;
        digits[count] = (48 + d) as u8;
        count = count + 1;
        n = n / 10;
    }
    let x: u64 = x0;
    while (count > 0) {
        count = count - 1;
        drawChar(fb, pitch, x, y0, (digits[count] as u8) as int, color, scale);
        x = x + 6 * scale;
    }
}

function drawInput(fb: u32*, pitch: u64, buf: u8*, len: int) => void {
    fillRect(fb, pitch, 110, 388, 540, 24, 0x00C0C0C0);
    drawChar(fb, pitch, 120, 392, 62, 0x00101010, 2);                     // '>'
    let i: int = 0;
    while (i < len) {
        drawChar(fb, pitch, 144 + (i as u64) * 12, 392, (buf[i] as u8) as int, 0x00101010, 2);
        i = i + 1;
    }
    drawChar(fb, pitch, 144 + (len as u64) * 12, 392, 95, 0x00101010, 2);  // '_' cursor
}

function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    serialWriteln(COM1, "m3: start");

    let st: u64* = systab as u64*;
    let bs: u64* = st[12] as u64*;
    let locAddr: u64 = bs[40];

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
    if (status != 0) {
        serialWriteln(COM1, "m3: no GOP, halting");
        while (true) { asm("hlt"); }
    }

    let gp: u64* = gop as u64*;
    let mode: u64* = gp[3] as u64*;
    let info: u32* = mode[1] as u32*;
    let base: u64 = mode[3];
    let width: u64 = info[1] as u64;
    let height: u64 = info[2] as u64;
    let pitch: u64 = info[8] as u64;
    let fb: u32* = base as u32*;

    fontInit();
    serialWriteln(COM1, "m3: font ready");

    let WHITE: u32 = 0x00FFFFFF;
    let BLUE: u32 = 0x002050C0;
    let GREY: u32 = 0x00C0C0C0;
    fillRect(fb, pitch, 0, 0, width, height, 0x00182030);                 // desktop
    fillRect(fb, pitch, 0, 0, width, 40, BLUE);                           // top bar
    drawText(fb, pitch, 16, 8, "OMNISCRIPT OS", WHITE, 3);

    fillRect(fb, pitch, 100, 120, 560, 300, GREY);                        // window
    fillRect(fb, pitch, 100, 120, 560, 28, BLUE);                         // window title bar
    drawText(fb, pitch, 108, 126, "HELLO WINDOW", WHITE, 2);
    drawText(fb, pitch, 120, 170, "COMPILED BY OMNISCRIPT", 0x00101010, 2);
    drawText(fb, pitch, 120, 210, "RESOLUTION:", 0x00101010, 2);
    drawDec(fb, pitch, 120, 240, width, 0x00101010, 2);
    drawText(fb, pitch, 240, 240, "X", 0x00101010, 2);
    drawDec(fb, pitch, 270, 240, height, 0x00101010, 2);
    drawText(fb, pitch, 120, 300, "ABCDEFGHIJKLM", 0x00101010, 2);
    drawText(fb, pitch, 120, 330, "NOPQRSTUVWXYZ 0123456789", 0x00101010, 2);
    drawText(fb, pitch, 120, 360, "abc xyz :.-!>_/", 0x00101010, 2);

    serialWriteln(COM1, "m3: painted, type on the keyboard");

    // EFI_SYSTEM_TABLE.ConIn at byte 48 -> slot 6; EFI_SIMPLE_TEXT_INPUT_PROTOCOL.ReadKeyStroke at byte 8 -> slot 1.
    // ReadKeyStroke(This, EFI_INPUT_KEY*) fills {u16 ScanCode, u16 UnicodeChar} (read here as one u32) and
    // returns 0 on success, EFI_NOT_READY when no key is waiting.
    let conIn: u64* = st[6] as u64*;
    let readKeyAddr: u64 = conIn[1];
    let readKey: fn(void*, void*) => u64 = readKeyAddr as fn(void*, void*) => u64;

    let typed: u8[64];
    let len: int = 0;
    let keyBuf: u32 = 0;
    let shK: u32 = 16;
    drawInput(fb, pitch, &typed[0], len);

    while (true) {
        keyBuf = 0;
        let rs: u64 = readKey(conIn as void*, (&keyBuf) as void*);
        if (rs == 0) {
            let uni: int = ((keyBuf >> shK) & 0xFFFF) as int;
            serialWrite(COM1, "key ");
            serialWriteHex(COM1, uni as u64);
            serialWrite(COM1, "\n");
            if (uni == 13) {
                len = 0;
            }
            if (uni == 8) {
                if (len > 0) {
                    len = len - 1;
                }
            }
            if (uni >= 32 && uni < 127 && len < 40) {
                typed[len] = uni as u8;
                len = len + 1;
            }
            drawInput(fb, pitch, &typed[0], len);
        }
    }
    return 0;
}
