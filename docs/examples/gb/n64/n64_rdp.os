// n64/n64_rdp.os  Reality Display Processor: software rasterizer driven by 64 bit commands (w0, w1).
// n64_gfx_hle.os forwards RDP commands to rdpCommand(), calls rdpTexRect() for texture rectangles and rdpTriangle() for triangles it already transformed.
// DONE: colour image / Z image / texture image, scissor, fill rect (+ 1 cycle flat rect), tiles (SET_TILE / SET_TILESIZE), TMEM loads (LOAD_BLOCK / LOAD_TILE / LOAD_TLUT),
//   texel fetch RGBA16, RGBA32 (approximate), CI4/CI8 (+TLUT, RGBA16 or IA16), IA4/8/16, I4/8, clamp / mirror / mask, colour combiner (1 and 2 cycle, RGB + alpha),
//   alpha compare, Z compare + update, alpha blend (force-blend only), texture rectangles (1 cycle + copy, flip), perspective correct Gouraud triangles.
// SIMPLIFIED / TODO: no coverage / AA, point sampling only (no bilinear / 3 point), TEX1 = TEX0, no LOD / mipmaps, no fog, no dither, noise = 0, no YUV, no key,
//   fill rect only for 16/32 bit images, blender = "cc*a + framebuffer*(1-a)" only, Z buffer stores z*64 uncompressed.
// Session 5: debug logging removed, only the texels the combiner reads are sampled, triangle scanlines skip pixels outside the triangle.
// Session 4: TLUT base fixed at TMEM 0x800 (was overwritten by every palette load -> wrong CI4 colours), RGBA32 split into RG (low 2KB) / BA (high 2KB) banks,
//   shift_s / shift_t implemented, alpha compare only for mode 1 (threshold).

const RDP_SET_CIMG: int = 63;
const RDP_SET_ZIMG: int = 62;
const RDP_SET_TIMG: int = 61;
const RDP_SET_COMBINE: int = 60;
const RDP_SET_ENVCOL: int = 59;
const RDP_SET_PRIMCOL: int = 58;
const RDP_SET_BLENDCOL: int = 57;
const RDP_SET_FOGCOL: int = 56;
const RDP_SET_FILLCOL: int = 55;
const RDP_FILL_RECT: int = 54;
const RDP_SET_TILE: int = 53;
const RDP_LOAD_TILE: int = 52;
const RDP_LOAD_BLOCK: int = 51;
const RDP_SET_TILESIZE: int = 50;
const RDP_LOAD_TLUT: int = 48;
const RDP_SET_OTHERMODES: int = 47;
const RDP_SET_SCISSOR: int = 45;
const RDP_FULL_SYNC: int = 41;
const RDP_TEX_RECT: int = 36;
const RDP_TEX_RECT_FLIP: int = 37;

let RDP_W0: i64[64];
let RDP_W1: i64[64];
let RDP_TMEM: u8[4096];

let RDP_CI_ADDR: i64 = 0;
let RDP_CI_SIZE: int = 2;
let RDP_CI_WIDTH: int = 320;
let RDP_ZI_ADDR: i64 = 0;
let RDP_FRM: int = 0;
let RDP_TI_ADDR: i64 = 0;
let RDP_TI_FMT: int = 0;
let RDP_TI_SIZE: int = 2;
let RDP_TI_WIDTH: int = 1;
let RDP_FILL: i64 = 0;
let RDP_CYCLE: int = 0;                      // 0 = 1 cycle, 1 = 2 cycle, 2 = copy, 3 = fill
let RDP_OMH: i64 = 0;                        // other modes: w0 low 24 bits / w1
let RDP_OML: i64 = 0;
let RDP_SX0: int = 0;
let RDP_SY0: int = 0;
let RDP_SX1: int = 320;
let RDP_SY1: int = 240;
let RDP_PRIMC: int[4];                       // r g b a
let RDP_ENVC: int[4];
let RDP_BLENDC: int[4];
let RDP_FOGC: int[4];
let RDP_PRIMLOD: int = 0;
let RDP_CK: int[16];                         // decoded combiner selectors: [0..3] rgb abcd cycle0, [4..7] alpha abcd c0, [8..11] rgb c1, [12..15] alpha c1
let RDP_CBTEX: bool = false;                 // does the combiner read a texel at all?
let RDP_C0T0: bool = false;                  // which texel inputs each combiner cycle reads
let RDP_C0T1: bool = false;
let RDP_C1T0: bool = false;
let RDP_C1T1: bool = false;
let RDP_TFMT: int[8];
let RDP_TSIZ: int[8];
let RDP_TLINE: int[8];
let RDP_TTMEM: int[8];
let RDP_TPAL: int[8];
let RDP_TCMT: int[8];
let RDP_TCMS: int[8];
let RDP_TMT: int[8];
let RDP_TMS: int[8];
let RDP_TSL: int[8];                         // tile size in 10.2
let RDP_TTL: int[8];
let RDP_TSH: int[8];
let RDP_TTH: int[8];
let RDP_TLUTB: int = 2048;                   // palette area is always TMEM 0x800, never moved
let RDP_TFS: int[8];                         // shift_s / shift_t of SET_TILE (0..10 = right shift, 11..15 = left shift by 16 - n)
let RDP_TFT: int[8];
let RDP_TRI_TILE: int = 0;

let CB_COMB: double[4];
let CB_TEX: double[4];                       // TEXEL0
let CB_TEX1: double[4];                      // TEXEL1 (tile + 1)
let RDP_DBGN: int = 0;
let CB_SHD: double[4];
let CB_OUT: double[4];
let TR_X: double[3];
let TR_Y: double[3];
let TR_Z: double[3];
let TR_IW: double[3];
let TR_R: double[3];
let TR_G: double[3];
let TR_B: double[3];
let TR_A: double[3];
let TR_S: double[3];                         // s * (1/w), tile texel units
let TR_T: double[3];

// debug dump of the first 150 texture / combiner commands (only with --debug)
function rdpDbg(op: int, w0: i64, w1: i64) => void {
    if (!N64_DEBUG) { return; }
    if (RDP_DBGN >= 150) { return; }
    if (op == 53 || op == 52 || op == 51 || op == 50 || op == 61 || op == 60 || op == 47 || op == 48) {
        RDP_DBGN = RDP_DBGN + 1;
        let t: Str.String;
        t.append("RDPCMD ");
        t.appendInt(op);
        t.append(" w0=");
        n64Hex(&t, w0, 8);
        t.append(" w1=");
        n64Hex(&t, w1, 8);
        Console.println(t.cstr());
    }
}

function rdpAbs(v: double) => double { if (v < 0.0) { return 0.0 - v; } return v; }
function rdpFloorI(v: double) => int { return cpFloor(v) as int; }
function rdpClamp255(v: double) => double { if (v < 0.0) { return 0.0; } if (v > 255.0) { return 255.0; } return v; }

let RDP_FBR: int[4];
// ---------------------------------------------------------------- colour image access
function rdpReadFB(x: int, y: int) => void {          // CB_OUT-independent: result in CB_TEX is reused by caller, so write to FBR
    let o: int = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 2;
    RDP_FBR[0] = 0; RDP_FBR[1] = 0; RDP_FBR[2] = 0; RDP_FBR[3] = 255;
    if (RDP_CI_SIZE == 3) { o = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 4; }
    if (o < 0 || o + 3 >= N64_RDRAM_SIZE) { return; }
    if (RDP_CI_SIZE == 2) {
        let p: int = n64Be16(N64_RDRAM, o) as int;
        let r: int = (p >> 11) & 31;
        let g: int = (p >> 6) & 31;
        let b: int = (p >> 1) & 31;
        RDP_FBR[0] = (r << 3) | (r >> 2);
        RDP_FBR[1] = (g << 3) | (g >> 2);
        RDP_FBR[2] = (b << 3) | (b >> 2);
        RDP_FBR[3] = (p & 1) * 255;
    } else if (RDP_CI_SIZE == 3) {
        RDP_FBR[0] = N64_RDRAM[o] as int;
        RDP_FBR[1] = N64_RDRAM[o + 1] as int;
        RDP_FBR[2] = N64_RDRAM[o + 2] as int;
        RDP_FBR[3] = N64_RDRAM[o + 3] as int;
    }
}
function rdpWriteFB(x: int, y: int, r: int, g: int, b: int, a: int) => void {
    if (RDP_CI_SIZE == 2) {
        let o: int = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 2;
        if (o >= 0 && o + 1 < N64_RDRAM_SIZE) {
            let p: int = ((r >> 3) << 11) | ((g >> 3) << 6) | ((b >> 3) << 1);
            if (a >= 128) { p = p | 1; }
            n64Put16(N64_RDRAM, o, p as i64);
        }
    } else if (RDP_CI_SIZE == 3) {
        let o: int = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 4;
        if (o >= 0 && o + 3 < N64_RDRAM_SIZE) {
            N64_RDRAM[o] = r as u8; N64_RDRAM[o + 1] = g as u8; N64_RDRAM[o + 2] = b as u8; N64_RDRAM[o + 3] = a as u8;
        }
    }
}

// ---------------------------------------------------------------- texture memory loads
function rdpBits(size: int) => int { return 4 << size; }

function rdpLoadBlock(w0: i64, w1: i64) => void {
    let tile: int = ((w1 >> 24) & 7) as int;
    let sl: int = ((w0 >> 12) & 4095) as int;
    let tl: int = (w0 & 4095) as int;
    let sh: int = ((w1 >> 12) & 4095) as int;
    let dxt: int = (w1 & 4095) as int;
    let texels: int = sh - sl + 1;
    if (texels <= 0) { return; }
    let bytes: int = (texels * rdpBits(RDP_TI_SIZE)) >> 3;
    let words: int = (bytes + 7) >> 3;
    let src: int = (RDP_TI_ADDR as int) + (((tl * RDP_TI_WIDTH + sl) * rdpBits(RDP_TI_SIZE)) >> 3);
    let dst: int = RDP_TTMEM[tile] * 8;
    if (RDP_TI_SIZE == 3) {                                 // RGBA32: RG into the low 2KB, BA into the high 2KB; line parity counts 64 bit RDRAM words
        for (let i32: int = 0; i32 < texels; i32 = i32 + 1) {
            let t32: int = 0;
            if (dxt != 0) { t32 = (((i32 >> 1) * dxt) >> 11) & 1; }
            let sa32: int = src + i32 * 4;
            let da32: int = ((dst + i32 * 2) ^ (t32 * 4)) & 2047;
            if (sa32 >= 0 && sa32 + 3 < N64_RDRAM_SIZE) {
                RDP_TMEM[da32] = N64_RDRAM[sa32];
                RDP_TMEM[da32 + 1] = N64_RDRAM[sa32 + 1];
                RDP_TMEM[da32 + 2048] = N64_RDRAM[sa32 + 2];
                RDP_TMEM[da32 + 2049] = N64_RDRAM[sa32 + 3];
            }
        }
        return;
    }
    for (let wd: int = 0; wd < words; wd = wd + 1) {
        let swap: int = 0;
        if (dxt != 0) { swap = ((wd * dxt) >> 11) & 1; }
        for (let k: int = 0; k < 8; k = k + 1) {
            let sa: int = src + wd * 8 + k;
            let da: int = (dst + wd * 8 + (k ^ (swap * 4))) & 4095;
            if (sa >= 0 && sa < N64_RDRAM_SIZE) { RDP_TMEM[da] = N64_RDRAM[sa]; }
        }
    }
}

function rdpLoadTile(w0: i64, w1: i64) => void {
    let tile: int = ((w1 >> 24) & 7) as int;
    let sl: int = (((w0 >> 12) & 4095) as int) >> 2;
    let tl: int = ((w0 & 4095) as int) >> 2;
    let sh: int = (((w1 >> 12) & 4095) as int) >> 2;
    let th: int = ((w1 & 4095) as int) >> 2;
    let bits: int = rdpBits(RDP_TI_SIZE);
    let rowBytes: int = (((sh - sl + 1) * bits) + 7) >> 3;
    let dst: int = RDP_TTMEM[tile] * 8;
    let line: int = RDP_TLINE[tile] * 8;
    if (line <= 0) { line = (rowBytes + 7) & (~7); }
    if (bits == 32) {                                       // RGBA32: RG / BA banks, line = bytes of one bank
        let cols: int = sh - sl + 1;
        if (RDP_TLINE[tile] <= 0) { line = (cols * 2 + 7) & (~7); }
        for (let r32: int = 0; r32 <= th - tl; r32 = r32 + 1) {
            let src32: int = (RDP_TI_ADDR as int) + ((((tl + r32) * RDP_TI_WIDTH + sl) * 32) >> 3);
            for (let c32: int = 0; c32 < cols; c32 = c32 + 1) {
                let sb: int = src32 + c32 * 4;
                let db: int = ((dst + r32 * line + c32 * 2) ^ ((r32 & 1) * 4)) & 2047;
                if (sb >= 0 && sb + 3 < N64_RDRAM_SIZE) {
                    RDP_TMEM[db] = N64_RDRAM[sb];
                    RDP_TMEM[db + 1] = N64_RDRAM[sb + 1];
                    RDP_TMEM[db + 2048] = N64_RDRAM[sb + 2];
                    RDP_TMEM[db + 2049] = N64_RDRAM[sb + 3];
                }
            }
        }
        return;
    }
    for (let r: int = 0; r <= th - tl; r = r + 1) {
        let src: int = (RDP_TI_ADDR as int) + ((((tl + r) * RDP_TI_WIDTH + sl) * bits) >> 3);
        let swap: int = r & 1;
        for (let k: int = 0; k < rowBytes; k = k + 1) {
            let sa: int = src + k;
            let da: int = (dst + r * line + (k ^ (swap * 4))) & 4095;
            if (sa >= 0 && sa < N64_RDRAM_SIZE) { RDP_TMEM[da] = N64_RDRAM[sa]; }
        }
    }
}

function rdpLoadTlut(w0: i64, w1: i64) => void {
    let tile: int = ((w1 >> 24) & 7) as int;
    let sl: int = (((w0 >> 12) & 4095) as int) >> 2;
    let sh: int = (((w1 >> 12) & 4095) as int) >> 2;
    let cnt: int = sh - sl + 1;
    let dst: int = RDP_TTMEM[tile] * 8;
    let src: int = (RDP_TI_ADDR as int) + sl * 2;
    for (let e: int = 0; e < cnt; e = e + 1) {
        let sa: int = src + e * 2;
        if (sa >= 0 && sa + 1 < N64_RDRAM_SIZE) {
            let hi: u8 = N64_RDRAM[sa];
            let lo: u8 = N64_RDRAM[sa + 1];
            for (let c: int = 0; c < 4; c = c + 1) {
                RDP_TMEM[(dst + e * 8 + c * 2) & 4095] = hi;
                RDP_TMEM[(dst + e * 8 + c * 2 + 1) & 4095] = lo;
            }
        }
    }
}

// ---------------------------------------------------------------- texel fetch -> CB_TEX (0..255)
function rdpAxis(c: int, mask: int, clampF: bool, mirrorF: bool, maxc: int) => int {
    let v: int = c;
    if (clampF) {
        if (v < 0) { v = 0; }
        if (maxc >= 0 && v > maxc) { v = maxc; }
    } else if (mask > 0) {
        let m: int = 1 << mask;
        if (mirrorF && (v & m) != 0) { v = ~v; }
        v = v & (m - 1);
    }
    return v;
}

function rdpTlut(idx: int) => void {                      // CB_TEX from TLUT entry
    let a: int = (RDP_TLUTB + idx * 8) & 4095;
    let p: int = ((RDP_TMEM[a] as int) << 8) | (RDP_TMEM[(a + 1) & 4095] as int);
    if ((RDP_OMH & 16384) != 0) {                          // IA16
        let i: int = p >> 8;
        CB_TEX[0] = i as double; CB_TEX[1] = i as double; CB_TEX[2] = i as double; CB_TEX[3] = (p & 255) as double;
    } else {
        let r: int = (p >> 11) & 31;
        let g: int = (p >> 6) & 31;
        let b: int = (p >> 1) & 31;
        CB_TEX[0] = ((r << 3) | (r >> 2)) as double;
        CB_TEX[1] = ((g << 3) | (g >> 2)) as double;
        CB_TEX[2] = ((b << 3) | (b >> 2)) as double;
        CB_TEX[3] = ((p & 1) * 255) as double;
    }
}

function rdpShiftCoord(v: double, sh: int) => double {
    if (sh == 0) { return v; }
    if (sh <= 10) { return v / ((1 << sh) as double); }
    return v * ((1 << (16 - sh)) as double);
}

function rdpTexel(tile: int, sc: double, tc: double) => void {
    let sx: int = rdpFloorI(rdpShiftCoord(sc, RDP_TFS[tile]) - ((RDP_TSL[tile] as double) / 4.0));
    let ty: int = rdpFloorI(rdpShiftCoord(tc, RDP_TFT[tile]) - ((RDP_TTL[tile] as double) / 4.0));
    let maxs: int = -1;
    let maxt: int = -1;
    if (RDP_TSH[tile] > 0 || RDP_TSL[tile] > 0) { maxs = ((RDP_TSH[tile] - RDP_TSL[tile]) >> 2); }
    if (RDP_TTH[tile] > 0 || RDP_TTL[tile] > 0) { maxt = ((RDP_TTH[tile] - RDP_TTL[tile]) >> 2); }
    sx = rdpAxis(sx, RDP_TMS[tile] & 15, (RDP_TCMS[tile] & 2) != 0, (RDP_TCMS[tile] & 1) != 0, maxs);
    ty = rdpAxis(ty, RDP_TMT[tile] & 15, (RDP_TCMT[tile] & 2) != 0, (RDP_TCMT[tile] & 1) != 0, maxt);
    let fmt: int = RDP_TFMT[tile];
    let siz: int = RDP_TSIZ[tile];
    let base: int = RDP_TTMEM[tile] * 8 + ty * RDP_TLINE[tile] * 8;
    let swz: int = (ty & 1) * 4;
    let tlut: bool = (RDP_OMH & 32768) != 0;
    let r: double = 255.0; let g: double = 255.0; let b: double = 255.0; let a: double = 255.0;
    if (siz == 0) {
        let byte: int = RDP_TMEM[((base + (sx >> 1)) ^ swz) & 4095] as int;
        let nib: int = byte & 15;
        if ((sx & 1) == 0) { nib = byte >> 4; }
        if (fmt == 2) {
            if (tlut) { rdpTlut(RDP_TPAL[tile] * 16 + nib); return; }
            r = (nib * 17) as double; g = r; b = r; a = r;
        } else if (fmt == 3) {
            r = (((nib >> 1) * 255) / 7) as double; g = r; b = r; a = ((nib & 1) * 255) as double;
        } else { r = (nib * 17) as double; g = r; b = r; a = r; }
    } else if (siz == 1) {
        let byte: int = RDP_TMEM[((base + sx) ^ swz) & 4095] as int;
        if (fmt == 2) {
            if (tlut) { rdpTlut(byte); return; }
            r = byte as double; g = r; b = r; a = r;
        } else if (fmt == 3) {
            r = ((byte >> 4) * 17) as double; g = r; b = r; a = ((byte & 15) * 17) as double;
        } else { r = byte as double; g = r; b = r; a = r; }
    } else if (siz == 2) {
        let hi: int = RDP_TMEM[((base + sx * 2) ^ swz) & 4095] as int;
        let lo: int = RDP_TMEM[((base + sx * 2 + 1) ^ swz) & 4095] as int;
        let p: int = (hi << 8) | lo;
        if (fmt == 3) {
            r = hi as double; g = r; b = r; a = lo as double;
        } else if (fmt == 4) {
            r = hi as double; g = r; b = r; a = r;
        } else if (fmt == 2 && tlut) { rdpTlut(p & 255); return; }
        else {
            let rr: int = (p >> 11) & 31;
            let gg: int = (p >> 6) & 31;
            let bb: int = (p >> 1) & 31;
            r = ((rr << 3) | (rr >> 2)) as double;
            g = ((gg << 3) | (gg >> 2)) as double;
            b = ((bb << 3) | (bb >> 2)) as double;
            a = ((p & 1) * 255) as double;
        }
    } else {
        let o: int = ((base + sx * 2) ^ swz) & 2047;       // RGBA32: RG in the low 2KB, BA in the high 2KB
        r = RDP_TMEM[o] as double;
        g = RDP_TMEM[o + 1] as double;
        b = RDP_TMEM[o + 2048] as double;
        a = RDP_TMEM[o + 2049] as double;
    }
    CB_TEX[0] = r; CB_TEX[1] = g; CB_TEX[2] = b; CB_TEX[3] = a;
}

// TEXEL0 from tile, TEXEL1 from tile + 1 (CB_TEX / CB_TEX1). Only samples what the combiner reads; cycle 1 sees the two swapped.
function rdpTexels(tile: int, sc: double, tc: double) => void {
    let need0: bool = RDP_C0T0;
    let need1: bool = RDP_C0T1;
    if (RDP_CYCLE == 1) {
        need0 = need0 || RDP_C1T1;
        need1 = need1 || RDP_C1T0;
    }
    if (need1) {
        rdpTexel((tile + 1) & 7, sc, tc);
        CB_TEX1[0] = CB_TEX[0]; CB_TEX1[1] = CB_TEX[1]; CB_TEX1[2] = CB_TEX[2]; CB_TEX1[3] = CB_TEX[3];
    }
    if (need0) { rdpTexel(tile, sc, tc); }
}

// ---------------------------------------------------------------- colour combiner
function rdpCbCol(src: int, ch: int) => double {          // the colour sources shared by every slot
    if (src == 0) { return CB_COMB[ch]; }
    if (src == 1) { return CB_TEX[ch]; }
    if (src == 2) { return CB_TEX1[ch]; }
    if (src == 3) { return RDP_PRIMC[ch] as double; }
    if (src == 4) { return CB_SHD[ch]; }
    if (src == 5) { return RDP_ENVC[ch] as double; }
    return 0.0;
}

function rdpCbRgbA(code: int, ch: int) => double { if (code == 6) { return 255.0; } if (code >= 7) { return 0.0; } return rdpCbCol(code, ch); }
function rdpCbRgbB(code: int, ch: int) => double { if (code >= 6) { return 0.0; } return rdpCbCol(code, ch); }
function rdpCbRgbD(code: int, ch: int) => double { if (code == 6) { return 255.0; } if (code >= 7) { return 0.0; } return rdpCbCol(code, ch); }
function rdpCbRgbC(code: int, ch: int) => double {
    if (code <= 5) { return rdpCbCol(code, ch); }
    if (code == 7) { return CB_COMB[3]; }
    if (code == 8) { return CB_TEX[3]; }
    if (code == 9) { return CB_TEX1[3]; }
    if (code == 10) { return RDP_PRIMC[3] as double; }
    if (code == 11) { return CB_SHD[3]; }
    if (code == 12) { return RDP_ENVC[3] as double; }
    if (code == 14) { return RDP_PRIMLOD as double; }
    return 0.0;
}
function rdpCbAlABD(code: int) => double {
    if (code == 0) { return CB_COMB[3]; }
    if (code == 1) { return CB_TEX[3]; }
    if (code == 2) { return CB_TEX1[3]; }
    if (code == 3) { return RDP_PRIMC[3] as double; }
    if (code == 4) { return CB_SHD[3]; }
    if (code == 5) { return RDP_ENVC[3] as double; }
    if (code == 6) { return 255.0; }
    return 0.0;
}
function rdpCbAlC(code: int) => double {
    if (code == 1) { return CB_TEX[3]; }
    if (code == 2) { return CB_TEX1[3]; }
    if (code == 3) { return RDP_PRIMC[3] as double; }
    if (code == 4) { return CB_SHD[3]; }
    if (code == 5) { return RDP_ENVC[3] as double; }
    if (code == 6) { return RDP_PRIMLOD as double; }
    return 0.0;
}

function rdpCbCycle(k: int) => void {                     // k = 0 (cycle 0) or 8 (cycle 1). Result in CB_OUT.
    for (let ch: int = 0; ch < 3; ch = ch + 1) {
        let a: double = rdpCbRgbA(RDP_CK[k], ch);
        let b: double = rdpCbRgbB(RDP_CK[k + 1], ch);
        let c: double = rdpCbRgbC(RDP_CK[k + 2], ch);
        let d: double = rdpCbRgbD(RDP_CK[k + 3], ch);
        CB_OUT[ch] = rdpClamp255((a - b) * c / 255.0 + d);
    }
    let aa: double = rdpCbAlABD(RDP_CK[k + 4]);
    let ab: double = rdpCbAlABD(RDP_CK[k + 5]);
    let ac: double = rdpCbAlC(RDP_CK[k + 6]);
    let ad: double = rdpCbAlABD(RDP_CK[k + 7]);
    CB_OUT[3] = rdpClamp255((aa - ab) * ac / 255.0 + ad);
}

function rdpCombine() => void {                           // inputs CB_TEX, CB_SHD -> CB_COMB
    CB_COMB[0] = 0.0; CB_COMB[1] = 0.0; CB_COMB[2] = 0.0; CB_COMB[3] = 0.0;
    rdpCbCycle(0);
    for (let i: int = 0; i < 4; i = i + 1) { CB_COMB[i] = CB_OUT[i]; }
    if (RDP_CYCLE == 1) {                                  // cycle 1 sees the texels swapped (TEXEL0 = tile+1 sample)
        for (let w: int = 0; w < 4; w = w + 1) { let tq: double = CB_TEX[w]; CB_TEX[w] = CB_TEX1[w]; CB_TEX1[w] = tq; }
        rdpCbCycle(8);
        for (let j: int = 0; j < 4; j = j + 1) { CB_COMB[j] = CB_OUT[j]; }
        for (let w2: int = 0; w2 < 4; w2 = w2 + 1) { let tq2: double = CB_TEX[w2]; CB_TEX[w2] = CB_TEX1[w2]; CB_TEX1[w2] = tq2; }
    }
}

// does the cycle at selector base k read the texel with source code src (ac = its code as "texel alpha" in the RGB C slot)?
function rdpCbReads(k: int, src: int, ac: int) => bool {
    if (RDP_CK[k] == src || RDP_CK[k + 1] == src || RDP_CK[k + 3] == src) { return true; }
    if (RDP_CK[k + 2] == src || RDP_CK[k + 2] == ac) { return true; }
    return RDP_CK[k + 4] == src || RDP_CK[k + 5] == src || RDP_CK[k + 6] == src || RDP_CK[k + 7] == src;
}

function rdpDecodeCombine(w0: i64, w1: i64) => void {
    RDP_CK[0] = ((w0 >> 20) & 15) as int;
    RDP_CK[1] = ((w1 >> 28) & 15) as int;
    RDP_CK[2] = ((w0 >> 15) & 31) as int;
    RDP_CK[3] = ((w1 >> 15) & 7) as int;
    RDP_CK[4] = ((w0 >> 12) & 7) as int;
    RDP_CK[5] = ((w1 >> 12) & 7) as int;
    RDP_CK[6] = ((w0 >> 9) & 7) as int;
    RDP_CK[7] = ((w1 >> 9) & 7) as int;
    RDP_CK[8] = ((w0 >> 5) & 15) as int;
    RDP_CK[9] = ((w1 >> 24) & 15) as int;
    RDP_CK[10] = (w0 & 31) as int;
    RDP_CK[11] = ((w1 >> 6) & 7) as int;
    RDP_CK[12] = ((w1 >> 21) & 7) as int;
    RDP_CK[13] = ((w1 >> 3) & 7) as int;
    RDP_CK[14] = ((w1 >> 18) & 7) as int;
    RDP_CK[15] = (w1 & 7) as int;
    RDP_C0T0 = rdpCbReads(0, 1, 8);
    RDP_C0T1 = rdpCbReads(0, 2, 9);
    RDP_C1T0 = rdpCbReads(8, 1, 8);
    RDP_C1T1 = rdpCbReads(8, 2, 9);
    RDP_CBTEX = RDP_C0T0 || RDP_C0T1 || RDP_C1T0 || RDP_C1T1;
}

// ---------------------------------------------------------------- per pixel: alpha compare, Z, blend, write. CB_COMB holds the final colour.
function rdpPlot(x: int, y: int, zi: int, useZ: bool) => void {
    let a: double = CB_COMB[3];
    if ((RDP_OML & 3) == 1 && a < (RDP_BLENDC[3] as double)) { return; }      // alpha compare against the blend colour alpha
    let zo: int = 0;
    if (useZ && RDP_ZI_ADDR != 0 && (RDP_OML & 48) != 0) {
        zo = (RDP_ZI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 2;
        if (zo < 0 || zo + 1 >= N64_RDRAM_SIZE) { return; }
        if ((RDP_OML & 16) != 0) {
            let old: int = n64Be16(N64_RDRAM, zo) as int;
            if (zi > old) { return; }
        }
        if ((RDP_OML & 32) != 0) { n64Put16(N64_RDRAM, zo, zi as i64); }
    }
    let r: double = CB_COMB[0];
    let g: double = CB_COMB[1];
    let b: double = CB_COMB[2];
    if ((RDP_OML & 16384) != 0 && RDP_CYCLE < 2) {                            // force blend: cc * a + framebuffer * (1 - a)
        rdpReadFB(x, y);
        let k: double = a / 255.0;
        r = r * k + (RDP_FBR[0] as double) * (1.0 - k);
        g = g * k + (RDP_FBR[1] as double) * (1.0 - k);
        b = b * k + (RDP_FBR[2] as double) * (1.0 - k);
        a = 255.0;
    }
    rdpWriteFB(x, y, r as int, g as int, b as int, a as int);
}

// ---------------------------------------------------------------- fill rect
function rdpFillRect(w0: i64, w1: i64) => void {
    let xl: int = ((w0 >> 12) & 4095) as int;
    let yl: int = (w0 & 4095) as int;
    let xh: int = ((w1 >> 12) & 4095) as int;
    let yh: int = (w1 & 4095) as int;
    let x0: int = xh >> 2;
    let y0: int = yh >> 2;
    let x1: int = xl >> 2;
    let y1: int = yl >> 2;
    if (RDP_CYCLE >= 2) { x1 = x1 + 1; y1 = y1 + 1; }
    if (x0 < RDP_SX0) { x0 = RDP_SX0; }
    if (y0 < RDP_SY0) { y0 = RDP_SY0; }
    if (x1 > RDP_SX1) { x1 = RDP_SX1; }
    if (y1 > RDP_SY1) { y1 = RDP_SY1; }
    if (RDP_CYCLE < 2) {                                   // 1 / 2 cycle: flat rectangle through the combiner (prim colour etc.)
        CB_TEX[0] = 255.0; CB_TEX[1] = 255.0; CB_TEX[2] = 255.0; CB_TEX[3] = 255.0;
        CB_TEX1[0] = 255.0; CB_TEX1[1] = 255.0; CB_TEX1[2] = 255.0; CB_TEX1[3] = 255.0;
        CB_SHD[0] = 255.0; CB_SHD[1] = 255.0; CB_SHD[2] = 255.0; CB_SHD[3] = 255.0;
        rdpCombine();
        for (let y: int = y0; y < y1; y = y + 1) {
            for (let x: int = x0; x < x1; x = x + 1) { rdpPlot(x, y, 0, false); }
        }
        return;
    }
    if (RDP_CI_SIZE == 2) {
        for (let y: int = y0; y < y1; y = y + 1) {
            for (let x: int = x0; x < x1; x = x + 1) {
                let o: int = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 2;
                if (o >= 0 && o + 1 < N64_RDRAM_SIZE) {
                    if ((x & 1) == 0) { n64Put16(N64_RDRAM, o, RDP_FILL >> 16); } else { n64Put16(N64_RDRAM, o, RDP_FILL); }
                }
            }
        }
    } else if (RDP_CI_SIZE == 3) {
        for (let y: int = y0; y < y1; y = y + 1) {
            for (let x: int = x0; x < x1; x = x + 1) {
                let o: int = (RDP_CI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 4;
                if (o >= 0 && o + 3 < N64_RDRAM_SIZE) { n64Put32(N64_RDRAM, o, RDP_FILL); }
            }
        }
    } else {
        n64Note(5, "FILL_RECTANGLE into an 8 bit / 4 bit colour image is not written (n64/n64_rdp.os rdpFillRect)");
    }
}

// ---------------------------------------------------------------- texture rectangle. st = s10.5 s | t, dd = s5.10 dsdx | dtdy (the two RDPHALF words the display list code merged)
function rdpTexRect(w0: i64, w1: i64, st: i64, dd: i64, flip: bool) => void {
    let tile: int = ((w1 >> 24) & 7) as int;
    let xl: int = ((w0 >> 12) & 4095) as int;
    let yl: int = (w0 & 4095) as int;
    let xh: int = ((w1 >> 12) & 4095) as int;
    let yh: int = (w1 & 4095) as int;
    let x0: int = xh >> 2;
    let y0: int = yh >> 2;
    let x1: int = xl >> 2;
    let y1: int = yl >> 2;
    let s0: double = (n64Sx16((st >> 16) & 65535) as double) / 32.0;
    let t0: double = (n64Sx16(st & 65535) as double) / 32.0;
    let dsdx: double = (n64Sx16((dd >> 16) & 65535) as double) / 1024.0;
    let dtdy: double = (n64Sx16(dd & 65535) as double) / 1024.0;
    let copy: bool = RDP_CYCLE == 2;
    if (copy) { dsdx = dsdx / 4.0; x1 = x1 + 1; y1 = y1 + 1; }
    let bx0: int = x0; let by0: int = y0;
    if (x0 < RDP_SX0) { x0 = RDP_SX0; }
    if (y0 < RDP_SY0) { y0 = RDP_SY0; }
    if (x1 > RDP_SX1) { x1 = RDP_SX1; }
    if (y1 > RDP_SY1) { y1 = RDP_SY1; }
    CB_SHD[0] = 255.0; CB_SHD[1] = 255.0; CB_SHD[2] = 255.0; CB_SHD[3] = 255.0;
    for (let y: int = y0; y < y1; y = y + 1) {
        for (let x: int = x0; x < x1; x = x + 1) {
            let sc: double = 0.0;
            let tc: double = 0.0;
            if (flip) {                                    // flipped: s advances with y, t with x
                sc = s0 + ((y - by0) as double) * dsdx;
                tc = t0 + ((x - bx0) as double) * dtdy;
            } else {
                sc = s0 + ((x - bx0) as double) * dsdx;
                tc = t0 + ((y - by0) as double) * dtdy;
            }
            if (copy) { rdpTexel(tile, sc, tc); } else { rdpTexels(tile, sc, tc); }
            if (copy) {
                if ((RDP_OML & 1) == 0 || CB_TEX[3] >= 128.0) {
                    rdpWriteFB(x, y, CB_TEX[0] as int, CB_TEX[1] as int, CB_TEX[2] as int, CB_TEX[3] as int);
                }
            } else {
                rdpCombine();
                rdpPlot(x, y, 0, false);
            }
        }
    }
}

// ---------------------------------------------------------------- triangle (screen space, filled by n64_gfx_hle.os into TR_*)
let RDP_SPA: int = 0;                        // pixel range [RDP_SPA, RDP_SPB) of the current scanline
let RDP_SPB: int = 0;

// narrow the range to where one barycentric weight can be >= 0. v = weight at pixel x0, d = its change per pixel. One pixel of slack, the exact test stays in the loop.
function rdpSpan(v: double, d: double, x0: int) => void {
    if (d == 0.0) {
        if (v < 0.0 - 0.000001) { RDP_SPB = RDP_SPA; }
        return;
    }
    let c: double = (x0 as double) - v / d;
    if (c < -100000.0) { c = -100000.0; }
    if (c > 100000.0) { c = 100000.0; }
    if (d > 0.0) {
        let lo: int = rdpFloorI(c) - 1;
        if (lo > RDP_SPA) { RDP_SPA = lo; }
    } else {
        let hi: int = rdpFloorI(c) + 2;
        if (hi < RDP_SPB) { RDP_SPB = hi; }
    }
}
function rdpEdge(ax: double, ay: double, bx: double, by: double, px: double, py: double) => double {
    return (bx - ax) * (py - ay) - (by - ay) * (px - ax);
}

function rdpTriangle() => void {
    let area: double = rdpEdge(TR_X[0], TR_Y[0], TR_X[1], TR_Y[1], TR_X[2], TR_Y[2]);
    if (area == 0.0) { return; }
    let minx: double = TR_X[0]; let maxx: double = TR_X[0];
    let miny: double = TR_Y[0]; let maxy: double = TR_Y[0];
    for (let i: int = 1; i < 3; i = i + 1) {
        if (TR_X[i] < minx) { minx = TR_X[i]; }
        if (TR_X[i] > maxx) { maxx = TR_X[i]; }
        if (TR_Y[i] < miny) { miny = TR_Y[i]; }
        if (TR_Y[i] > maxy) { maxy = TR_Y[i]; }
    }
    let x0: int = rdpFloorI(minx);
    let x1: int = rdpFloorI(maxx) + 1;
    let y0: int = rdpFloorI(miny);
    let y1: int = rdpFloorI(maxy) + 1;
    if (x0 < RDP_SX0) { x0 = RDP_SX0; }
    if (y0 < RDP_SY0) { y0 = RDP_SY0; }
    if (x1 > RDP_SX1) { x1 = RDP_SX1; }
    if (y1 > RDP_SY1) { y1 = RDP_SY1; }
    let inv: double = 1.0 / area;
    let tile: int = RDP_TRI_TILE & 7;
    let d0: double = (TR_Y[1] - TR_Y[2]) * inv;                 // change of l0 / l1 per pixel in x
    let d1: double = (TR_Y[2] - TR_Y[0]) * inv;
    for (let y: int = y0; y < y1; y = y + 1) {
        let py: double = (y as double) + 0.5;
        let sx0: double = (x0 as double) + 0.5;
        let a0: double = rdpEdge(TR_X[1], TR_Y[1], TR_X[2], TR_Y[2], sx0, py) * inv;
        let a1: double = rdpEdge(TR_X[2], TR_Y[2], TR_X[0], TR_Y[0], sx0, py) * inv;
        RDP_SPA = x0; RDP_SPB = x1;
        rdpSpan(a0, d0, x0);
        rdpSpan(a1, d1, x0);
        rdpSpan(1.0 - a0 - a1, 0.0 - d0 - d1, x0);
        for (let x: int = RDP_SPA; x < RDP_SPB; x = x + 1) {
            let px: double = (x as double) + 0.5;
            let l0: double = rdpEdge(TR_X[1], TR_Y[1], TR_X[2], TR_Y[2], px, py) * inv;
            let l1: double = rdpEdge(TR_X[2], TR_Y[2], TR_X[0], TR_Y[0], px, py) * inv;
            let l2: double = 1.0 - l0 - l1;
            if (l0 >= 0.0 && l1 >= 0.0 && l2 >= 0.0) {
                let zf: double = l0 * TR_Z[0] + l1 * TR_Z[1] + l2 * TR_Z[2];
                let zi: int = zf as int;
                if (zi < 0) { zi = 0; }
                if (zi > 65535) { zi = 65535; }
                let go: bool = true;
                if (RDP_ZI_ADDR != 0 && (RDP_OML & 16) != 0) {            // early Z test saves the texture work
                    let zo: int = (RDP_ZI_ADDR as int) + (y * RDP_CI_WIDTH + x) * 2;
                    if (zo >= 0 && zo + 1 < N64_RDRAM_SIZE) { if (zi > (n64Be16(N64_RDRAM, zo) as int)) { go = false; } }
                }
                if (go) {
                    CB_SHD[0] = l0 * TR_R[0] + l1 * TR_R[1] + l2 * TR_R[2];
                    CB_SHD[1] = l0 * TR_G[0] + l1 * TR_G[1] + l2 * TR_G[2];
                    CB_SHD[2] = l0 * TR_B[0] + l1 * TR_B[1] + l2 * TR_B[2];
                    CB_SHD[3] = l0 * TR_A[0] + l1 * TR_A[1] + l2 * TR_A[2];
                    if (RDP_CBTEX) {
                        let iw: double = l0 * TR_IW[0] + l1 * TR_IW[1] + l2 * TR_IW[2];
                        if (iw < 0.0000001) { iw = 0.0000001; }
                        let sc: double = (l0 * TR_S[0] + l1 * TR_S[1] + l2 * TR_S[2]) / iw;
                        let tc: double = (l0 * TR_T[0] + l1 * TR_T[1] + l2 * TR_T[2]) / iw;
                        rdpTexels(tile, sc, tc);
                    }
                    rdpCombine();
                    rdpPlot(x, y, zi, true);
                }
            }
        }
    }
}

function rdpTriangleCmd(op: int, w0: i64, w1: i64) => void {
    n64Note(3, "raw RDP triangle command (0x08..0x0F) ignored: only triangles from the F3D/F3DEX/F3DEX2 HLE are drawn (n64/n64_rdp.os rdpTriangleCmd)");
}

function rdpCommand(w0: i64, w1: i64) => void {
    let op: int = ((w0 >> 24) & 63) as int;
    RDP_W0[op] = w0;
    RDP_W1[op] = w1;
    rdpDbg(op, w0, w1);
    if (op == RDP_SET_CIMG) {
        RDP_CI_SIZE = ((w0 >> 19) & 3) as int;
        RDP_CI_WIDTH = ((w0 & 4095) + 1) as int;
        RDP_CI_ADDR = w1 & 16777215;
    } else if (op == RDP_SET_ZIMG) {
        RDP_ZI_ADDR = w1 & 16777215;
    } else if (op == RDP_SET_TIMG) {
        RDP_TI_FMT = ((w0 >> 21) & 7) as int;
        RDP_TI_SIZE = ((w0 >> 19) & 3) as int;
        RDP_TI_WIDTH = ((w0 & 4095) + 1) as int;
        RDP_TI_ADDR = w1 & 16777215;
    } else if (op == RDP_SET_COMBINE) {
        rdpDecodeCombine(w0, w1);
    } else if (op == RDP_SET_PRIMCOL) {
        RDP_PRIMLOD = (w0 & 255) as int;
        RDP_PRIMC[0] = ((w1 >> 24) & 255) as int; RDP_PRIMC[1] = ((w1 >> 16) & 255) as int; RDP_PRIMC[2] = ((w1 >> 8) & 255) as int; RDP_PRIMC[3] = (w1 & 255) as int;
    } else if (op == RDP_SET_ENVCOL) {
        RDP_ENVC[0] = ((w1 >> 24) & 255) as int; RDP_ENVC[1] = ((w1 >> 16) & 255) as int; RDP_ENVC[2] = ((w1 >> 8) & 255) as int; RDP_ENVC[3] = (w1 & 255) as int;
    } else if (op == RDP_SET_BLENDCOL) {
        RDP_BLENDC[0] = ((w1 >> 24) & 255) as int; RDP_BLENDC[1] = ((w1 >> 16) & 255) as int; RDP_BLENDC[2] = ((w1 >> 8) & 255) as int; RDP_BLENDC[3] = (w1 & 255) as int;
    } else if (op == RDP_SET_FOGCOL) {
        RDP_FOGC[0] = ((w1 >> 24) & 255) as int; RDP_FOGC[1] = ((w1 >> 16) & 255) as int; RDP_FOGC[2] = ((w1 >> 8) & 255) as int; RDP_FOGC[3] = (w1 & 255) as int;
    } else if (op == RDP_SET_FILLCOL) {
        RDP_FILL = w1 & N64_M32;
    } else if (op == RDP_SET_SCISSOR) {
        RDP_SX0 = ((w0 >> 14) & 1023) as int;
        RDP_SY0 = ((w0 >> 2) & 1023) as int;
        RDP_SX1 = ((w1 >> 14) & 1023) as int;
        RDP_SY1 = ((w1 >> 2) & 1023) as int;
    } else if (op == RDP_SET_OTHERMODES) {
        RDP_OMH = w0 & 16777215;
        RDP_OML = w1 & N64_M32;
        RDP_CYCLE = ((w0 >> 20) & 3) as int;
    } else if (op == RDP_SET_TILE) {
        let t: int = ((w1 >> 24) & 7) as int;
        RDP_TFMT[t] = ((w0 >> 21) & 7) as int;
        RDP_TSIZ[t] = ((w0 >> 19) & 3) as int;
        RDP_TLINE[t] = ((w0 >> 9) & 511) as int;
        RDP_TTMEM[t] = (w0 & 511) as int;
        RDP_TPAL[t] = ((w1 >> 20) & 15) as int;
        RDP_TCMT[t] = ((w1 >> 18) & 3) as int;
        RDP_TMT[t] = ((w1 >> 14) & 15) as int;
        RDP_TCMS[t] = ((w1 >> 8) & 3) as int;
        RDP_TMS[t] = ((w1 >> 4) & 15) as int;
        RDP_TFS[t] = (w1 & 15) as int;
        RDP_TFT[t] = ((w1 >> 10) & 15) as int;
    } else if (op == RDP_SET_TILESIZE) {
        let t2: int = ((w1 >> 24) & 7) as int;
        RDP_TSL[t2] = ((w0 >> 12) & 4095) as int;
        RDP_TTL[t2] = (w0 & 4095) as int;
        RDP_TSH[t2] = ((w1 >> 12) & 4095) as int;
        RDP_TTH[t2] = (w1 & 4095) as int;
    } else if (op == RDP_LOAD_BLOCK) {
        rdpLoadBlock(w0, w1);
    } else if (op == RDP_LOAD_TILE) {
        rdpLoadTile(w0, w1);
    } else if (op == RDP_LOAD_TLUT) {
        rdpLoadTlut(w0, w1);
    } else if (op == RDP_FILL_RECT) {
        rdpFillRect(w0, w1);
    } else if (op == RDP_FULL_SYNC) {
        RDP_FRM = RDP_FRM + 1;
        miRaise(MI_DP);
    } else if (op >= 8 && op <= 15) {
        rdpTriangleCmd(op, w0, w1);
    }
    // TEX_RECT is handled by the display list code (it has to merge the two RDPHALF words), everything else is a sync or stored state
}
