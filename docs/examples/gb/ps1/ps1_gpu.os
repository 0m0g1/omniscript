// ps1/ps1_gpu.os  GPU: GP0 / GP1 command processing, VRAM transfers and a software rasteriser.
// Done: flat / gouraud / textured (4, 8, 15 bit + CLUT) triangles and quads, rectangles, lines and polylines,
//       semi-transparency (4 modes), mask bit, texture window, drawing area / offset, fill, VRAM copies, 15 and 24 bit display.
// Not done: dithering, textured-rectangle flip bits, display range registers (the picture always starts at the
//       display start and has the width / height of the display mode), interlace field timing, perspective correction (the PS1 has none).

// EXPERIMENT (engine overlap bug: FB landed 49584 bytes inside VRAM): FB first, padding around VRAM.
let FB: u8[1228800];            // RGBA output, FBW x FBH packed (max 640 x 480)
let GPAD1: u8[262144];
let VRAM: u16[524288];          // 1024 x 512 pixels, 15 bit colour, bit 15 = mask
let GPAD2: u8[262144];
let FBW: int = 320;
let FBH: int = 240;

let GPFIFO: i64[16];            // words of the GP0 command being collected (12 is the longest)
let GPN: int = 0;
let GPNEED: int = 1;
let ENVLOG: int = 0;           // debug: draw-environment / display commands (E1-E5, GP1 00/05-08) still to print
let GPTRACE: int = 0;           // debug: number of GP0 / GP1 commands still to print
let GPMODE: int = 0;            // 0 = commands, 1 = CPU -> VRAM pixel data, 2 = line / polyline vertices

// CPU -> VRAM (GP0 A0) and VRAM -> CPU (GP0 C0) transfers
let XFX: int = 0;
let XFY: int = 0;
let XFW: int = 1;
let XFC: int = 0;               // pixel index inside the rectangle
let XFREM: int = 0;             // pixels still to receive
let RDX: int = 0;
let RDY: int = 0;
let RDW: int = 1;
let RDC: int = 0;
let RDREM: int = 0;
let GPREADV: i64 = 0;           // value GPUREAD returns

// draw environment
let DA_X1: int = 0;
let DA_Y1: int = 0;
let DA_X2: int = 1023;
let DA_Y2: int = 511;
let OFFX: int = 0;
let OFFY: int = 0;
let TPX: int = 0;               // texture page base in pixels (x = n * 64)
let TPY: int = 0;               // 0 or 256
let TPD: int = 0;               // 0 = 4 bit, 1 = 8 bit, 2 = 15 bit
let SEMI: int = 0;              // semi-transparency mode 0..3
let DITHER: int = 0;
let DRAWDISP: int = 0;
let TEXDIS: int = 0;
let TWMX: int = 0;              // texture window mask / offset in 8 pixel units
let TWMY: int = 0;
let TWOX: int = 0;
let TWOY: int = 0;
let SETMASK: int = 0;
let CHKMASK: int = 0;
let CLUTX: int = 0;
let CLUTY: int = 0;

// display
let DSPX: int = 0;
let DSPY: int = 0;
let HRES1: int = 0;
let HRES2: int = 0;
let VRES: int = 0;
let VMODE: int = 0;
let DEPTH24: int = 0;
let VINTER: int = 0;
let DSPOFF: int = 1;
let GPIRQ: int = 0;
let DMADIR: int = 0;

// scratch for the primitive being drawn
let VX: int[4];
let VY: int[4];
let VR: int[4];
let VG: int[4];
let VB: int[4];
let VU: int[4];
let VV: int[4];

// polyline state
let PLN: int = 0;
let PLPX: int = 0;
let PLPY: int = 0;
let PLPR: int = 0;
let PLPG: int = 0;
let PLPB: int = 0;
let PLCR: int = 0;
let PLCG: int = 0;
let PLCB: int = 0;
let PLCOL: bool = false;
let PLGOUR: bool = false;
let PLSEMI: bool = false;
let PLPOLY: bool = false;

function vramR(x: int, y: int) => int {
    return VRAM[((y & 511) << 10) + (x & 1023)];
}

function vramW(x: int, y: int, v: int) => void {
    VRAM[((y & 511) << 10) + (x & 1023)] = v as u16;
}

function rgb15(r: int, g: int, b: int) => int {
    return (r >> 3) | ((g >> 3) << 5) | ((b >> 3) << 10);
}

// 4x4 dither offsets (-4..3), stored as digits "value + 4"
let DTAB: char* = "0415627315047362";

function dClamp(v: int) => int {
    let r: int = v;
    if (r < 0) { r = 0; }
    if (r > 255) { r = 255; }
    return r;
}

// like rgb15, but with the PS1 ordered dither (used for gouraud shaded polygons when DITHER is on)
function rgb15d(r: int, g: int, b: int, x: int, y: int) => int {
    let o: int = ((DTAB[((y & 3) << 2) + (x & 3)] as int) - 52);
    return rgb15(dClamp(r + o), dClamp(g + o), dClamp(b + o));
}

function blendCh(b: int, f: int, mode: int) => int {
    let r: int = 0;
    if (mode == 0) { r = (b + f) >> 1; }
    else if (mode == 1) { r = b + f; }
    else if (mode == 2) { r = b - f; }
    else { r = b + (f >> 2); }
    if (r < 0) { r = 0; }
    if (r > 31) { r = 31; }
    return r;
}

// Writes one pixel (x, y already inside the drawing area). col = 15 bit colour.
function plotPix(x: int, y: int, col: int, semiOn: bool) => void {
    let idx: int = (y << 10) + x;
    let bg: int = VRAM[idx];
    if (CHKMASK != 0 && (bg & 0x8000) != 0) { return; }
    let c: int = col & 0x7FFF;
    if (semiOn) {
        let r: int = blendCh(bg & 31, c & 31, SEMI);
        let g: int = blendCh((bg >> 5) & 31, (c >> 5) & 31, SEMI);
        let b: int = blendCh((bg >> 10) & 31, (c >> 10) & 31, SEMI);
        c = r | (g << 5) | (b << 10);
    }
    VRAM[idx] = (c | (SETMASK << 15)) as u16;
}

// Texel at (u, v) of the current texture page, through the texture window and the CLUT. 0 = transparent.
function texFetch(u: int, v: int) => int {
    let uu: int = (u & 255 & (255 - TWMX * 8)) | ((TWOX & TWMX) * 8);
    let vv: int = (v & 255 & (255 - TWMY * 8)) | ((TWOY & TWMY) * 8);
    let t: int = 0;
    if (TPD == 0) {
        let w: int = VRAM[((TPY + vv) << 10) + ((TPX + (uu >> 2)) & 1023)];
        let ci: int = (w >> ((uu & 3) * 4)) & 15;
        t = VRAM[(CLUTY << 10) + ((CLUTX + ci) & 1023)];
    } else if (TPD == 1) {
        let w: int = VRAM[((TPY + vv) << 10) + ((TPX + (uu >> 1)) & 1023)];
        let ci: int = (w >> ((uu & 1) * 8)) & 255;
        t = VRAM[(CLUTY << 10) + ((CLUTX + ci) & 1023)];
    } else {
        t = VRAM[((TPY + vv) << 10) + ((TPX + uu) & 1023)];
    }
    return t;
}

// texel channel (0..31) * vertex colour (0x80 = neutral)
function mod5(t: int, c: int) => int {
    let v: int = (t * c) >> 7;
    if (v > 31) { v = 31; }
    return v;
}

function texColor(t: int, r: int, g: int, b: int, rawTex: bool) => int {
    let c: int = t & 0x7FFF;
    if (!rawTex) { c = mod5(t & 31, r) | (mod5((t >> 5) & 31, g) << 5) | (mod5((t >> 10) & 31, b) << 10); }
    return c;
}

// Triangle from vertices a, b, c of VX/VY/VR/VG/VB/VU/VV.
function drawTri(a: int, b: int, c: int, tex: bool, gour: bool, semiP: bool, rawTex: bool) => void {
    let i1: int = b;
    let i2: int = c;
    let x0: int = VX[a];
    let y0: int = VY[a];
    let x1: int = VX[i1];
    let y1: int = VY[i1];
    let x2: int = VX[i2];
    let y2: int = VY[i2];
    let area: int = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
    if (area == 0) { return; }
    if (area < 0) {
        i1 = c;
        i2 = b;
        x1 = VX[i1];
        y1 = VY[i1];
        x2 = VX[i2];
        y2 = VY[i2];
        area = 0 - area;
    }
    let minx: int = x0;
    if (x1 < minx) { minx = x1; }
    if (x2 < minx) { minx = x2; }
    let maxx: int = x0;
    if (x1 > maxx) { maxx = x1; }
    if (x2 > maxx) { maxx = x2; }
    let miny: int = y0;
    if (y1 < miny) { miny = y1; }
    if (y2 < miny) { miny = y2; }
    let maxy: int = y0;
    if (y1 > maxy) { maxy = y1; }
    if (y2 > maxy) { maxy = y2; }
    if (maxx - minx > 1023 || maxy - miny > 511) { return; }
    if (minx < DA_X1) { minx = DA_X1; }
    if (maxx > DA_X2) { maxx = DA_X2; }
    if (miny < DA_Y1) { miny = DA_Y1; }
    if (maxy > DA_Y2) { maxy = DA_Y2; }
    if (minx > maxx || miny > maxy) { return; }

    let r0: int = VR[a];
    let g0: int = VG[a];
    let b0: int = VB[a];
    let r1: int = VR[i1];
    let g1: int = VG[i1];
    let b1: int = VB[i1];
    let r2: int = VR[i2];
    let g2: int = VG[i2];
    let b2: int = VB[i2];
    let u0: int = VU[a];
    let t0: int = VV[a];
    let u1: int = VU[i1];
    let t1: int = VV[i1];
    let u2: int = VU[i2];
    let t2: int = VV[i2];
    // top-left fill rule: an edge only owns the pixels exactly on it when it is a top or left edge
    let bias0: int = 0 - 1;
    if (y1 > y2 || (y1 == y2 && x2 > x1)) { bias0 = 0; }
    let bias1: int = 0 - 1;
    if (y2 > y0 || (y2 == y0 && x0 > x2)) { bias1 = 0; }
    let bias2: int = 0 - 1;
    if (y0 > y1 || (y0 == y1 && x1 > x0)) { bias2 = 0; }

    for (let y: int = miny; y <= maxy; y = y + 1) {
        for (let x: int = minx; x <= maxx; x = x + 1) {
            let w0: int = (x1 - x) * (y2 - y) - (x2 - x) * (y1 - y);
            let w1: int = (x2 - x) * (y0 - y) - (x0 - x) * (y2 - y);
            let w2: int = area - w0 - w1;
            if (w0 + bias0 >= 0 && w1 + bias1 >= 0 && w2 + bias2 >= 0) {
                let pr: int = r0;
                let pg: int = g0;
                let pb: int = b0;
                if (gour) {
                    pr = (r0 * w0 + r1 * w1 + r2 * w2) / area;
                    pg = (g0 * w0 + g1 * w1 + g2 * w2) / area;
                    pb = (b0 * w0 + b1 * w1 + b2 * w2) / area;
                }
                if (tex) {
                    let pu: int = (u0 * w0 + u1 * w1 + u2 * w2) / area;
                    let pv: int = (t0 * w0 + t1 * w1 + t2 * w2) / area;
                    let t: int = texFetch(pu, pv);
                    if (t != 0) {
                        plotPix(x, y, texColor(t, pr, pg, pb, rawTex), semiP && ((t & 0x8000) != 0));
                    }
                } else {
                    if (gour && DITHER != 0) { plotPix(x, y, rgb15d(pr, pg, pb, x, y), semiP); }
                    else { plotPix(x, y, rgb15(pr, pg, pb), semiP); }
                }
            }
        }
    }
}

function drawRect(x: int, y: int, w: int, h: int, r: int, g: int, b: int, tex: bool, semiP: bool, rawTex: bool, u0: int, v0: int) => void {
    let flat: int = rgb15(r, g, b);
    for (let py: int = y; py < y + h; py = py + 1) {
        if (py >= DA_Y1 && py <= DA_Y2) {
            for (let px: int = x; px < x + w; px = px + 1) {
                if (px >= DA_X1 && px <= DA_X2) {
                    if (tex) {
                        let t: int = texFetch(u0 + (px - x), v0 + (py - y));
                        if (t != 0) { plotPix(px, py, texColor(t, r, g, b, rawTex), semiP && ((t & 0x8000) != 0)); }
                    } else {
                        plotPix(px, py, flat, semiP);
                    }
                }
            }
        }
    }
}

function drawLine(x0: int, y0: int, x1: int, y1: int, r0: int, g0: int, b0: int, r1: int, g1: int, b1: int, gour: bool, semiP: bool) => void {
    let dx: int = x1 - x0;
    let dy: int = y1 - y0;
    let adx: int = dx;
    if (adx < 0) { adx = 0 - adx; }
    let ady: int = dy;
    if (ady < 0) { ady = 0 - ady; }
    let n: int = adx;
    if (ady > n) { n = ady; }
    if (n > 1023) { return; }
    for (let i: int = 0; i <= n; i = i + 1) {
        let x: int = x0;
        let y: int = y0;
        let r: int = r0;
        let g: int = g0;
        let b: int = b0;
        if (n > 0) {
            x = x0 + (dx * i) / n;
            y = y0 + (dy * i) / n;
            if (gour) {
                r = r0 + ((r1 - r0) * i) / n;
                g = g0 + ((g1 - g0) * i) / n;
                b = b0 + ((b1 - b0) * i) / n;
            }
        }
        if (x >= DA_X1 && x <= DA_X2 && y >= DA_Y1 && y <= DA_Y2) { plotPix(x, y, rgb15(r, g, b), semiP); }
    }
}

// GP0 02: fill rectangle (ignores the drawing area and the mask bit, x / width are multiples of 16)
function gpFill(cw: i64, xy: i64, wh: i64) => void {
    let c: int = rgb15((cw & 255) as int, ((cw >> 8) & 255) as int, ((cw >> 16) & 255) as int);
    let x: int = (xy & 0x3F0) as int;
    let y: int = ((xy >> 16) & 0x1FF) as int;
    let w: int = (wh & 0x3FF) as int;
    w = ((w + 15) >> 4) << 4;
    let h: int = ((wh >> 16) & 0x1FF) as int;
    for (let j: int = 0; j < h; j = j + 1) {
        for (let i: int = 0; i < w; i = i + 1) { vramW(x + i, y + j, c); }
    }
}

// GP0 80: VRAM -> VRAM copy
function gpCopy(src: i64, dst: i64, wh: i64) => void {
    let sx: int = (src & 0x3FF) as int;
    let sy: int = ((src >> 16) & 0x1FF) as int;
    let dx: int = (dst & 0x3FF) as int;
    let dy: int = ((dst >> 16) & 0x1FF) as int;
    let w: int = ((((wh & 0x3FF) - 1) & 0x3FF) + 1) as int;
    let h: int = (((((wh >> 16) & 0x1FF) - 1) & 0x1FF) + 1) as int;
    for (let j: int = 0; j < h; j = j + 1) {
        for (let i: int = 0; i < w; i = i + 1) {
            let di: int = (((dy + j) & 511) << 10) + ((dx + i) & 1023);
            if (CHKMASK == 0 || (VRAM[di] & 0x8000) == 0) {
                let p: int = vramR(sx + i, sy + j);
                VRAM[di] = (p | (SETMASK << 15)) as u16;
            }
        }
    }
}

// CPU -> VRAM: two pixels per word, low half first
function xferWord(w: i64) => void {
    for (let k: int = 0; k < 2; k = k + 1) {
        if (XFREM > 0) {
            let px: int = ((w >> (k * 16)) & 0xFFFF) as int;
            let cx: int = XFC % XFW;
            let cy: int = XFC / XFW;
            let di: int = (((XFY + cy) & 511) << 10) + ((XFX + cx) & 1023);
            if (CHKMASK == 0 || (VRAM[di] & 0x8000) == 0) { VRAM[di] = (px | (SETMASK << 15)) as u16; }
            XFC = XFC + 1;
            XFREM = XFREM - 1;
        }
    }
    if (XFREM == 0) { GPMODE = 0; }
}

// GPUREAD (also used by DMA channel 2 towards RAM)
function gpuReadData() => i64 {
    if (RDREM > 0) {
        let wv: i64 = 0;
        for (let k: int = 0; k < 2; k = k + 1) {
            if (RDREM > 0) {
                let cx: int = RDC % RDW;
                let cy: int = RDC / RDW;
                let p: int = vramR(RDX + cx, RDY + cy);
                wv = wv | ((p as i64) << (k * 16));
                RDC = RDC + 1;
                RDREM = RDREM - 1;
            }
        }
        GPREADV = wv;
    }
    return GPREADV;
}

function gpuStat() => i64 {
    let lo: int = (TPX >> 6) | ((TPY >> 8) << 4) | (SEMI << 5) | (TPD << 7) | (DITHER << 9) | (DRAWDISP << 10) | (SETMASK << 11) | (CHKMASK << 12) | (1 << 13) | (TEXDIS << 15) | (HRES2 << 16) | (HRES1 << 17) | (VRES << 19) | (VMODE << 20) | (DEPTH24 << 21) | (VINTER << 22) | (DSPOFF << 23) | (GPIRQ << 24);
    let s: i64 = lo as i64;
    s = s | 0x14000000;                       // bit 26 ready for commands, bit 28 ready for DMA data
    if (RDREM > 0) { s = s | 0x08000000; }    // bit 27 ready to send VRAM data
    if (DMADIR == 1 || DMADIR == 2) { s = s | 0x02000000; }
    if (DMADIR == 3 && RDREM > 0) { s = s | 0x02000000; }
    s = s | ((DMADIR as i64) << 29);
    if (VINTER != 0 && (FRAMES & 1) != 0) { s = s | B31; }
    return s;
}

function gpuReset() => void {
    GPN = 0;
    GPMODE = 0;
    XFREM = 0;
    RDREM = 0;
    GPREADV = 0;
    DA_X1 = 0;
    DA_Y1 = 0;
    DA_X2 = 1023;
    DA_Y2 = 511;
    OFFX = 0;
    OFFY = 0;
    TPX = 0;
    TPY = 0;
    TPD = 0;
    SEMI = 0;
    DITHER = 0;
    DRAWDISP = 0;
    TEXDIS = 0;
    TWMX = 0;
    TWMY = 0;
    TWOX = 0;
    TWOY = 0;
    SETMASK = 0;
    CHKMASK = 0;
    DSPX = 0;
    DSPY = 0;
    HRES1 = 0;
    HRES2 = 0;
    VRES = 0;
    VMODE = 0;
    DEPTH24 = 0;
    VINTER = 0;
    DSPOFF = 1;
    GPIRQ = 0;
    DMADIR = 0;
}

function cmdWords(cmd: int) => int {
    let n: int = 1;
    if (cmd == 0x02) { n = 3; }
    else if (cmd >= 0x20 && cmd < 0x40) {
        let nv: int = 3;
        if ((cmd & 8) != 0) { nv = 4; }
        let per: int = 1;
        if ((cmd & 4) != 0) { per = 2; }
        n = 1 + nv * per;
        if ((cmd & 0x10) != 0) { n = n + nv - 1; }
    } else if (cmd >= 0x60 && cmd < 0x80) {
        n = 2;
        if ((cmd & 4) != 0) { n = n + 1; }
        if (((cmd >> 3) & 3) == 0) { n = n + 1; }
    } else if (cmd >= 0x80 && cmd < 0xA0) { n = 4; }
    else if (cmd >= 0xA0 && cmd < 0xE0) { n = 3; }
    return n;
}

function setTexPage(a: int) => void {
    TPX = (a & 15) * 64;
    TPY = ((a >> 4) & 1) * 256;
    SEMI = (a >> 5) & 3;
    TPD = (a >> 7) & 3;
    if (TPD == 3) { TPD = 2; }
}

function execPoly(cmd: int) => void {
    let w0: i64 = GPFIFO[0];
    let gour: bool = (cmd & 0x10) != 0;
    let nv: int = 3;
    if ((cmd & 8) != 0) { nv = 4; }
    let tex: bool = (cmd & 4) != 0;
    let semiP: bool = (cmd & 2) != 0;
    let rawTex: bool = (cmd & 1) != 0;
    let k: int = 1;
    for (let v: int = 0; v < nv; v = v + 1) {
        let cw: i64 = w0;
        if (v > 0 && gour) {
            cw = GPFIFO[k];
            k = k + 1;
        }
        let xyw: i64 = GPFIFO[k];
        k = k + 1;
        let tw: i64 = 0;
        if (tex) {
            tw = GPFIFO[k];
            k = k + 1;
        }
        VR[v] = (cw & 255) as int;
        VG[v] = ((cw >> 8) & 255) as int;
        VB[v] = ((cw >> 16) & 255) as int;
        VX[v] = sext11(xyw) + OFFX;
        VY[v] = sext11(xyw >> 16) + OFFY;
        VU[v] = (tw & 255) as int;
        VV[v] = ((tw >> 8) & 255) as int;
        if (tex && v == 0) {
            CLUTX = (((tw >> 16) & 63) * 16) as int;
            CLUTY = ((tw >> 22) & 511) as int;
        }
        if (tex && v == 1) { setTexPage(((tw >> 16) & 0xFFFF) as int); }
    }
    drawTri(0, 1, 2, tex, gour, semiP, rawTex);
    if (nv == 4) { drawTri(1, 2, 3, tex, gour, semiP, rawTex); }
}

function execRect(cmd: int) => void {
    let w0: i64 = GPFIFO[0];
    let tex: bool = (cmd & 4) != 0;
    let semiP: bool = (cmd & 2) != 0;
    let rawTex: bool = (cmd & 1) != 0;
    let k: int = 1;
    let xy: i64 = GPFIFO[k];
    k = k + 1;
    let u0: int = 0;
    let v0: int = 0;
    if (tex) {
        let tw: i64 = GPFIFO[k];
        k = k + 1;
        u0 = (tw & 255) as int;
        v0 = ((tw >> 8) & 255) as int;
        CLUTX = (((tw >> 16) & 63) * 16) as int;
        CLUTY = ((tw >> 22) & 511) as int;
    }
    let size: int = (cmd >> 3) & 3;
    let w: int = 1;
    let h: int = 1;
    if (size == 0) {
        let wh: i64 = GPFIFO[k];
        w = (wh & 0x3FF) as int;
        h = ((wh >> 16) & 0x1FF) as int;
    } else if (size == 2) {
        w = 8;
        h = 8;
    } else if (size == 3) {
        w = 16;
        h = 16;
    }
    let x: int = sext11(xy) + OFFX;
    let y: int = sext11(xy >> 16) + OFFY;
    drawRect(x, y, w, h, (w0 & 255) as int, ((w0 >> 8) & 255) as int, ((w0 >> 16) & 255) as int, tex, semiP, rawTex, u0, v0);
}

function lineStart(w: i64, cmd: int) => void {
    PLGOUR = (cmd & 0x10) != 0;
    PLPOLY = (cmd & 8) != 0;
    PLSEMI = (cmd & 2) != 0;
    PLCR = (w & 255) as int;
    PLCG = ((w >> 8) & 255) as int;
    PLCB = ((w >> 16) & 255) as int;
    PLN = 0;
    PLCOL = false;
    GPMODE = 2;
}

function polyWord(w: i64) => void {
    if (PLPOLY && PLN >= 2 && (w & PL_MASK) == PL_TERM) {
        GPMODE = 0;
        return;
    }
    if (PLCOL) {
        PLCR = (w & 255) as int;
        PLCG = ((w >> 8) & 255) as int;
        PLCB = ((w >> 16) & 255) as int;
        PLCOL = false;
        return;
    }
    let x: int = sext11(w) + OFFX;
    let y: int = sext11(w >> 16) + OFFY;
    if (PLN > 0) { drawLine(PLPX, PLPY, x, y, PLPR, PLPG, PLPB, PLCR, PLCG, PLCB, PLGOUR, PLSEMI); }
    PLPX = x;
    PLPY = y;
    PLPR = PLCR;
    PLPG = PLCG;
    PLPB = PLCB;
    PLN = PLN + 1;
    if (PLGOUR) { PLCOL = true; }
    if (!PLPOLY && PLN >= 2) {
        GPMODE = 0;
        PLCOL = false;
    }
}

function gp0Exec() => void {
    let w0: i64 = GPFIFO[0];
    let cmd: int = ((w0 >> 24) & 255) as int;
    if (GPTRACE > 0 && QDBG != 0) {
        GPTRACE = GPTRACE - 1;
        Console.print("GP0");
        for (let ti: int = 0; ti < GPNEED && ti < 12; ti = ti + 1) {
            Console.print(" ");
            printHex(GPFIFO[ti]);
        }
        Console.print("\n");
    }
    if (QDBG != 0 && ENVLOG > 0 && cmd >= 0xE1 && cmd <= 0xE5) {
        ENVLOG = ENVLOG - 1;
        Console.print("ENV GP0 ");
        printHex(w0);
        Console.print("\n");
    }
    if (cmd == 0x02) { gpFill(w0, GPFIFO[1], GPFIFO[2]); }
    else if (cmd >= 0x20 && cmd < 0x40) { execPoly(cmd); }
    else if (cmd >= 0x60 && cmd < 0x80) { execRect(cmd); }
    else if (cmd >= 0x80 && cmd < 0xA0) { gpCopy(GPFIFO[1], GPFIFO[2], GPFIFO[3]); }
    else if (cmd >= 0xA0 && cmd < 0xC0) {
        XFX = (GPFIFO[1] & 0x3FF) as int;
        XFY = ((GPFIFO[1] >> 16) & 0x1FF) as int;
        XFW = ((((GPFIFO[2] & 0x3FF) - 1) & 0x3FF) + 1) as int;
        let h: int = (((((GPFIFO[2] >> 16) & 0x1FF) - 1) & 0x1FF) + 1) as int;
        XFC = 0;
        XFREM = XFW * h;
        GPMODE = 1;
    } else if (cmd >= 0xC0 && cmd < 0xE0) {
        RDX = (GPFIFO[1] & 0x3FF) as int;
        RDY = ((GPFIFO[1] >> 16) & 0x1FF) as int;
        RDW = ((((GPFIFO[2] & 0x3FF) - 1) & 0x3FF) + 1) as int;
        let h: int = (((((GPFIFO[2] >> 16) & 0x1FF) - 1) & 0x1FF) + 1) as int;
        RDC = 0;
        RDREM = RDW * h;
    } else if (cmd == 0xE1) {
        setTexPage((w0 & 0x1FF) as int);
        DITHER = ((w0 >> 9) & 1) as int;
        DRAWDISP = ((w0 >> 10) & 1) as int;
        TEXDIS = ((w0 >> 11) & 1) as int;
    } else if (cmd == 0xE2) {
        TWMX = (w0 & 31) as int;
        TWMY = ((w0 >> 5) & 31) as int;
        TWOX = ((w0 >> 10) & 31) as int;
        TWOY = ((w0 >> 15) & 31) as int;
    } else if (cmd == 0xE3) {
        DA_X1 = (w0 & 0x3FF) as int;
        DA_Y1 = ((w0 >> 10) & 0x1FF) as int;
    } else if (cmd == 0xE4) {
        DA_X2 = (w0 & 0x3FF) as int;
        DA_Y2 = ((w0 >> 10) & 0x1FF) as int;
    } else if (cmd == 0xE5) {
        OFFX = sext11(w0);
        OFFY = sext11(w0 >> 11);
    } else if (cmd == 0xE6) {
        SETMASK = (w0 & 1) as int;
        CHKMASK = ((w0 >> 1) & 1) as int;
    } else if (cmd == 0x1F) {
        GPIRQ = 1;
        irqRaise(1);
    }
}

function gp0Write(w: i64) => void {
    if (GPMODE == 1) { xferWord(w); return; }
    if (GPMODE == 2) { polyWord(w); return; }
    if (GPN == 0) {
        let cmd: int = ((w >> 24) & 255) as int;
        GPNEED = cmdWords(cmd);
        if (cmd >= 0x40 && cmd < 0x60) { lineStart(w, cmd); return; }
    }
    GPFIFO[GPN] = w;
    GPN = GPN + 1;
    if (GPN >= GPNEED) {
        GPN = 0;
        gp0Exec();
    }
}

function gp1Write(w: i64) => void {
    let cmd: int = ((w >> 24) & 255) as int;
    if (GPTRACE > 0 && QDBG != 0) {
        GPTRACE = GPTRACE - 1;
        Console.print("GP1 ");
        printHex(w);
        Console.print("\n");
    }
    if (QDBG != 0 && ENVLOG > 0 && (cmd == 0x00 || cmd == 0x05 || cmd == 0x06 || cmd == 0x07 || cmd == 0x08)) {
        ENVLOG = ENVLOG - 1;
        Console.print("ENV GP1 ");
        printHex(w);
        Console.print("\n");
    }
    if (cmd == 0x00) { gpuReset(); }
    else if (cmd == 0x01) { GPN = 0; GPMODE = 0; }
    else if (cmd == 0x02) { GPIRQ = 0; }
    else if (cmd == 0x03) { DSPOFF = (w & 1) as int; }
    else if (cmd == 0x04) { DMADIR = (w & 3) as int; }
    else if (cmd == 0x05) {
        DSPX = (w & 0x3FF) as int;
        DSPY = ((w >> 10) & 0x1FF) as int;
    } else if (cmd == 0x08) {
        HRES1 = (w & 3) as int;
        VRES = ((w >> 2) & 1) as int;
        VMODE = ((w >> 3) & 1) as int;
        DEPTH24 = ((w >> 4) & 1) as int;
        VINTER = ((w >> 5) & 1) as int;
        HRES2 = ((w >> 6) & 1) as int;
    } else if (cmd >= 0x10 && cmd < 0x20) {
        let n: int = (w & 7) as int;
        if (n == 2) { GPREADV = (TWMX | (TWMY << 5) | (TWOX << 10) | (TWOY << 15)) as i64; }
        else if (n == 3) { GPREADV = (DA_X1 | (DA_Y1 << 10)) as i64; }
        else if (n == 4) { GPREADV = (DA_X2 | (DA_Y2 << 10)) as i64; }
        else if (n == 5) { GPREADV = ((OFFX & 0x7FF) | ((OFFY & 0x7FF) << 11)) as i64; }
        else if (n == 7) { GPREADV = 2; }
        else { GPREADV = 0; }
    }
}

function dotDiv() => int {
    let d: int = 10;
    if (HRES2 != 0) { d = 7; }
    else if (HRES1 == 1) { d = 8; }
    else if (HRES1 == 2) { d = 5; }
    else if (HRES1 == 3) { d = 4; }
    return d;
}

// Converts the display area of VRAM into FB (RGBA, FBW x FBH). Call once per frame.
function gpuFrame() => void {
    let hres: int = 256;
    if (HRES2 != 0) { hres = 368; }
    else if (HRES1 == 1) { hres = 320; }
    else if (HRES1 == 2) { hres = 512; }
    else if (HRES1 == 3) { hres = 640; }
    let vres: int = 240;
    if (VRES != 0 && VINTER != 0) { vres = 480; }
    FBW = hres;
    FBH = vres;
    let o: int = 0;
    if (DSPOFF != 0) {
        for (let i: int = 0; i < hres * vres; i = i + 1) {
            FB[o] = 0 as u8;
            FB[o + 1] = 0 as u8;
            FB[o + 2] = 0 as u8;
            FB[o + 3] = 255 as u8;
            o = o + 4;
        }
    } else if (DEPTH24 == 0) {
        for (let y: int = 0; y < vres; y = y + 1) {
            let row: int = ((DSPY + y) & 511) << 10;
            for (let x: int = 0; x < hres; x = x + 1) {
                let p: int = VRAM[row + ((DSPX + x) & 1023)];
                let r: int = p & 31;
                let g: int = (p >> 5) & 31;
                let b: int = (p >> 10) & 31;
                FB[o] = ((r << 3) | (r >> 2)) as u8;
                FB[o + 1] = ((g << 3) | (g >> 2)) as u8;
                FB[o + 2] = ((b << 3) | (b >> 2)) as u8;
                FB[o + 3] = 255 as u8;
                o = o + 4;
            }
        }
    } else {
        for (let y: int = 0; y < vres; y = y + 1) {
            let row: int = ((DSPY + y) & 511) << 10;
            let bx: int = DSPX * 2;
            for (let x: int = 0; x < hres; x = x + 1) {
                for (let c: int = 0; c < 3; c = c + 1) {
                    let bi: int = bx + x * 3 + c;
                    let hw: int = VRAM[row + ((bi >> 1) & 1023)];
                    FB[o + c] = ((hw >> ((bi & 1) * 8)) & 255) as u8;
                }
                FB[o + 3] = 255 as u8;
                o = o + 4;
            }
        }
    }
}
