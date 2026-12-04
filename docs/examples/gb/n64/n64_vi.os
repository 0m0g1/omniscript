// n64/n64_vi.os  Video Interface: scans the framebuffer in RDRAM out to N64_FB (RGBA bytes) once per frame and raises the VI interrupt.
// Regs (base 0x04400000): 00 STATUS | 04 ORIGIN | 08 WIDTH | 0C V_INTR | 10 CURRENT | 14 BURST | 18 V_SYNC | 1C H_SYNC | 20 LEAP | 24 H_START | 28 V_START | 2C V_BURST | 30 X_SCALE | 34 Y_SCALE
// STATUS bits 0-1: pixel format (0 blank, 2 = RGBA5551, 3 = RGBA8888), bit 6 = interlaced (serrate).
// Output size is a simplification: width = 640 * X_SCALE / 1024, height 240 (480 when interlaced).
// TODO: real H_START / V_START cropping, bilinear resample + dither + divot filters (STATUS bits 8-9), gamma.

let N64_VI: i64[16];
let N64_FB: u8[1228800];                     // up to 640 x 480 x 4 bytes, same layout as ps1Pixels (R G B A). If colours look swapped, swap in viScanout.
let N64_FBW: int = 320;
let N64_FBH: int = 240;

function viRead(off: int) => i64 {
    if (off == 16) {                         // CURRENT line: advances through the frame so games waiting on it do not hang
        let line: i64 = (N64_FCYC * 262) / N64_FRAMECYC;
        return line & 510;
    }
    if (off >= 0 && off < 64) { return N64_VI[off >> 2]; }
    return 0;
}

function viWrite(off: int, v: i64) => void {
    if (off == 16) { miClear(MI_VI); return; }          // writing CURRENT acknowledges the VI interrupt
    if (off >= 0 && off < 64) { N64_VI[off >> 2] = v & N64_M32; }
}

function viScanout() => void {
    let fmt: int = (N64_VI[0] & 3) as int;
    let xs: int = (N64_VI[12] & 4095) as int;
    let w: int = (xs * 640) / 1024;
    if (w < 16 || w > 640) { w = 320; }
    let h: int = 240;
    if ((N64_VI[0] & 64) != 0) { h = 480; }
    N64_FBW = w;
    N64_FBH = h;
    let stride: int = (N64_VI[2] & 4095) as int;
    if (stride == 0) { stride = w; }
    let origin: int = (N64_VI[1] & 16777215) as int;
    let n: int = w * h * 4;
    if (fmt < 2 || origin == 0) {                       // blank: black
        for (let i: int = 0; i < n; i = i + 1) {
            if ((i & 3) == 3) { N64_FB[i] = 255 as u8; } else { N64_FB[i] = 0 as u8; }
        }
        return;
    }
    for (let y: int = 0; y < h; y = y + 1) {
        for (let x: int = 0; x < w; x = x + 1) {
            let o: int = (y * w + x) * 4;
            if (fmt == 2) {
                let a: int = origin + (y * stride + x) * 2;
                if (a >= 0 && a + 1 < N64_RDRAM_SIZE) {
                    let p: int = ((N64_RDRAM[a] as int) << 8) | (N64_RDRAM[a + 1] as int);
                    let r: int = (p >> 11) & 31;
                    let g: int = (p >> 6) & 31;
                    let b: int = (p >> 1) & 31;
                    N64_FB[o] = ((r << 3) | (r >> 2)) as u8;
                    N64_FB[o + 1] = ((g << 3) | (g >> 2)) as u8;
                    N64_FB[o + 2] = ((b << 3) | (b >> 2)) as u8;
                    N64_FB[o + 3] = 255 as u8;
                }
            } else {
                let a: int = origin + (y * stride + x) * 4;
                if (a >= 0 && a + 3 < N64_RDRAM_SIZE) {
                    N64_FB[o] = N64_RDRAM[a];
                    N64_FB[o + 1] = N64_RDRAM[a + 1];
                    N64_FB[o + 2] = N64_RDRAM[a + 2];
                    N64_FB[o + 3] = 255 as u8;
                }
            }
        }
    }
}

function viFrame() => void {
    miRaise(MI_VI);
    viScanout();
}
