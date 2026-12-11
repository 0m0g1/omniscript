// [emu] examples/programs/gb/emu/palettes.os: GB palettes. Included by emu.os (textual paste, order matters).
function setPal(p: int, s: int, r: int, g: int, b: int) => void {
    let i: int = (p * 4 + s) * 3;
    PAL[i] = r as u8;
    PAL[i + 1] = g as u8;
    PAL[i + 2] = b as u8;
}

// 4 palettes of 4 shades (light to dark): green, grey, pocket, warm.
function initPalettes() => void {
    setPal(0, 0, 0xE0, 0xF8, 0xD0);
    setPal(0, 1, 0x88, 0xC0, 0x70);
    setPal(0, 2, 0x34, 0x68, 0x56);
    setPal(0, 3, 0x08, 0x18, 0x20);
    setPal(1, 0, 0xFF, 0xFF, 0xFF);
    setPal(1, 1, 0xAA, 0xAA, 0xAA);
    setPal(1, 2, 0x55, 0x55, 0x55);
    setPal(1, 3, 0x00, 0x00, 0x00);
    setPal(2, 0, 0xC4, 0xCF, 0xA1);
    setPal(2, 1, 0x8B, 0x95, 0x6D);
    setPal(2, 2, 0x4D, 0x53, 0x3C);
    setPal(2, 3, 0x1F, 0x1F, 0x1F);
    setPal(3, 0, 0xFC, 0xE8, 0xC0);
    setPal(3, 1, 0xD8, 0xA0, 0x60);
    setPal(3, 2, 0x80, 0x50, 0x30);
    setPal(3, 3, 0x20, 0x10, 0x08);
}

function paletteName(p: int) => char* {
    let n: char* = "Palette: green";
    if (p == 1) { n = "Palette: grey"; }
    if (p == 2) { n = "Palette: pocket"; }
    if (p == 3) { n = "Palette: warm"; }
    return n;
}
