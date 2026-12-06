// n64/n64_rdp.os  Reality Display Processor: software rasterizer driven by 64 bit commands (w0, w1).
// n64_gfx_hle.os forwards RDP commands to rdpCommand(), calls rdpTexRect() for texture rectangles and rdpTriangle() for triangles it already transformed.
// DONE: colour image / Z image / texture image, scissor, fill rect (+ 1 cycle flat rect), tiles (SET_TILE / SET_TILESIZE), TMEM loads (LOAD_BLOCK / LOAD_TILE / LOAD_TLUT),
//   texel fetch RGBA16, RGBA32 (approximate), CI4/CI8 (+TLUT, RGBA16 or IA16), IA4/8/16, I4/8, clamp / mirror / mask, colour combiner (1 and 2 cycle, RGB + alpha),
//   alpha compare, Z compare + update, alpha blend (force-blend only), texture rectangles (1 cycle + copy, flip), perspective correct Gouraud triangles.
// SIMPLIFIED / TODO: no coverage / AA, point sampling only (no bilinear / 3 point), TEX1 = TEX0, no LOD / mipmaps, no fog, no dither, noise = 0, no YUV, no key,
//   fill rect only for 16/32 bit images, blender = "cc*a + framebuffer*(1-a)" only, Z buffer stores z*64 uncompressed.
// Session 6 (SPEED): the triangle loop is one flat loop with locals, attributes (Z, shade, 1/w, s/w, t/w) are stepped with plane gradients instead of 3 weighted sums per pixel,
//   no per pixel function calls except rdpTexel / rdpCombine / rdpPlot, colour / Z image offsets are computed per scanline and range checked once per scanline,
//   shade is only interpolated when the combiner reads it, texels go straight into the combiner table (TEXEL0/1 swap of cycle 1 is folded into the slot tables),
//   TLUT is decoded once into RDP_TLR/G/B/A (rebuilt when palette memory or the IA16 bit changes), per tile constants + texel class are cached (rdpTileCache),
//   divisions by 255 are multiplications, LOAD_BLOCK / LOAD_TILE copy whole words / rows with one range check, fill rect writes 8 bytes per loop turn.
//   With --debug every 120 full syncs one line "n64 rdp: ..." shows triangles / pixels / texrect pixels / fill pixels drawn.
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
let RDP_CBTEX: bool = false;                 // does the combiner read a texel at all? (refreshed by rdpPrep)
let RDP_C0T0: bool = false;                  // which texel inputs each combiner cycle reads
let RDP_C0T1: bool = false;
let RDP_C1T0: bool = false;
let RDP_C1T1: bool = false;
let RDP_CS0: bool = false;                   // does cycle 0 / cycle 1 read the shade colour?
let RDP_CS1: bool = false;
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
let CB_TEX: double[4];                       // (unused since session 6, the texels live in CBT rows 1 / 2)
let CB_TEX1: double[4];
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

// combiner inputs live in one table of rows of 4 values: 0 COMBINED, 1 TEXEL0, 2 TEXEL1, 3 PRIM, 4 SHADE, 5 ENV, 6 255, 7 0, 8 PRIM LOD (all four equal)
let CBT: double[36];
let RDP_CBI: int[16];
let RDP_CBS: int[16];
let RDP_K255: double = 0.00392156862745098;

// per draw state derived by rdpPrep()
let RDP_NT0: bool = false;                   // sample the tile into TEXEL0 row (CBT 4..7)
let RDP_NT1: bool = false;                   // sample tile + 1 into the TEXEL1 row (CBT 8..11)
let RDP_NSHD: bool = true;                   // the combiner reads shade
let RDP_ACMP: bool = false;                  // alpha compare (threshold mode)
let RDP_ACTH: double = 0.0;
let RDP_BLEND: bool = false;                 // force blend: cc * a + framebuffer * (1 - a)

// decoded TLUT (256 entries), rebuilt when TMEM palette memory or the IA16 flag changed
let RDP_TLR: double[256];
let RDP_TLG: double[256];
let RDP_TLB: double[256];
let RDP_TLA: double[256];
let RDP_TLDIRTY: bool = true;
let RDP_TLTYPE: int = 0 - 1;

// statistics (printed with --debug)
let RDP_ST_TRI: int = 0;
let RDP_ST_PIX: int = 0;
let RDP_ST_TXR: int = 0;
let RDP_ST_FIL: int = 0;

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

function rdpStatPrint() => void {
    let t: Str.String;
    t.append("n64 rdp: tris ");
    t.appendInt(RDP_ST_TRI);
    t.append(" tri-px ");
    t.appendInt(RDP_ST_PIX);
    t.append(" texrect-px ");
    t.appendInt(RDP_ST_TXR);
    t.append(" fill-px ");
    t.appendInt(RDP_ST_FIL);
    Console.println(t.cstr());
    RDP_ST_TRI = 0;
    RDP_ST_PIX = 0;
    RDP_ST_TXR = 0;
    RDP_ST_FIL = 0;
}

function rdpAbs(v: double) => double { if (v < 0.0) { return 0.0 - v; } return v; }
function rdpFloorI(v: double) => int { return cpFloor(v) as int; }
function rdpClamp255(v: double) => double { if (v < 0.0) { return 0.0; } if (v > 255.0) { return 255.0; } return v; }

let RDP_FBR: int[4];
// ---------------------------------------------------------------- colour image access (slow single pixel versions, the hot loops write directly)
function rdpReadFB(x: int, y: int) => void {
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
        RDP_TLDIRTY = true;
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
    if (dst + words * 8 > 2048) { RDP_TLDIRTY = true; }      // the load reaches the palette area
    if (src >= 0 && src + words * 8 <= N64_RDRAM_SIZE) {    // fast path: whole words, one range check. dst is a multiple of 8, so a word never wraps inside TMEM
        for (let wd: int = 0; wd < words; wd = wd + 1) {
            let sa: int = src + wd * 8;
            let da: int = (dst + wd * 8) & 4095;
            let sw: int = 0;
            if (dxt != 0) { sw = ((wd * dxt) >> 11) & 1; }
            if (sw == 0) {
                RDP_TMEM[da] = N64_RDRAM[sa]; RDP_TMEM[da + 1] = N64_RDRAM[sa + 1]; RDP_TMEM[da + 2] = N64_RDRAM[sa + 2]; RDP_TMEM[da + 3] = N64_RDRAM[sa + 3];
                RDP_TMEM[da + 4] = N64_RDRAM[sa + 4]; RDP_TMEM[da + 5] = N64_RDRAM[sa + 5]; RDP_TMEM[da + 6] = N64_RDRAM[sa + 6]; RDP_TMEM[da + 7] = N64_RDRAM[sa + 7];
            } else {
                RDP_TMEM[da + 4] = N64_RDRAM[sa]; RDP_TMEM[da + 5] = N64_RDRAM[sa + 1]; RDP_TMEM[da + 6] = N64_RDRAM[sa + 2]; RDP_TMEM[da + 7] = N64_RDRAM[sa + 3];
                RDP_TMEM[da] = N64_RDRAM[sa + 4]; RDP_TMEM[da + 1] = N64_RDRAM[sa + 5]; RDP_TMEM[da + 2] = N64_RDRAM[sa + 6]; RDP_TMEM[da + 3] = N64_RDRAM[sa + 7];
            }
        }
        return;
    }
    for (let wd2: int = 0; wd2 < words; wd2 = wd2 + 1) {    // slow path (source partly outside RDRAM)
        let swap: int = 0;
        if (dxt != 0) { swap = ((wd2 * dxt) >> 11) & 1; }
        for (let k: int = 0; k < 8; k = k + 1) {
            let sa2: int = src + wd2 * 8 + k;
            let da2: int = (dst + wd2 * 8 + (k ^ (swap * 4))) & 4095;
            if (sa2 >= 0 && sa2 < N64_RDRAM_SIZE) { RDP_TMEM[da2] = N64_RDRAM[sa2]; }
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
        RDP_TLDIRTY = true;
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
    if (dst + (th - tl + 1) * line + 8 > 2048) { RDP_TLDIRTY = true; }
    for (let r: int = 0; r <= th - tl; r = r + 1) {
        let src: int = (RDP_TI_ADDR as int) + ((((tl + r) * RDP_TI_WIDTH + sl) * bits) >> 3);
        let d0: int = dst + r * line;                       // dst and line are multiples of 8
        if (src >= 0 && src + rowBytes <= N64_RDRAM_SIZE) {
            if ((r & 1) == 0) {
                for (let k: int = 0; k < rowBytes; k = k + 1) { RDP_TMEM[(d0 + k) & 4095] = N64_RDRAM[src + k]; }
            } else {
                for (let k2: int = 0; k2 < rowBytes; k2 = k2 + 1) { RDP_TMEM[(d0 + (k2 ^ 4)) & 4095] = N64_RDRAM[src + k2]; }
            }
        } else {
            let swap: int = r & 1;
            for (let k3: int = 0; k3 < rowBytes; k3 = k3 + 1) {
                let sa: int = src + k3;
                let da: int = (d0 + (k3 ^ (swap * 4))) & 4095;
                if (sa >= 0 && sa < N64_RDRAM_SIZE) { RDP_TMEM[da] = N64_RDRAM[sa]; }
            }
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
    RDP_TLDIRTY = true;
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

// Decodes the 256 palette entries of TMEM 0x800 once. ty = 1: IA16 palette, 0: RGBA16 palette.
function rdpTlutBuild(ty: int) => void {
    for (let i: int = 0; i < 256; i = i + 1) {
        let a: int = (RDP_TLUTB + i * 8) & 4095;
        let p: int = ((RDP_TMEM[a] as int) << 8) | (RDP_TMEM[(a + 1) & 4095] as int);
        if (ty == 1) {
            let iv: int = p >> 8;
            RDP_TLR[i] = (iv as double); RDP_TLG[i] = (iv as double); RDP_TLB[i] = (iv as double); RDP_TLA[i] = ((p & 255) as double);
        } else {
            let r: int = (p >> 11) & 31;
            let g: int = (p >> 6) & 31;
            let b: int = (p >> 1) & 31;
            RDP_TLR[i] = (((r << 3) | (r >> 2)) as double);
            RDP_TLG[i] = (((g << 3) | (g >> 2)) as double);
            RDP_TLB[i] = (((b << 3) | (b >> 2)) as double);
            RDP_TLA[i] = (((p & 1) * 255) as double);
        }
    }
    RDP_TLDIRTY = false;
    RDP_TLTYPE = ty;
}

// ---------------------------------------------------------------- texel fetch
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

function rdpShiftCoord(v: double, sh: int) => double {
    if (sh == 0) { return v; }
    if (sh <= 10) { return v / ((1 << sh) as double); }
    return v * ((1 << (16 - sh)) as double);
}

// Per tile constants, refreshed once per triangle / texture rectangle (rdpTileCache) instead of once per texel.
let TC_SL: double[8];                        // tile size low s / t in texels
let TC_TL: double[8];
let TC_SS: double[8];                        // coordinate multiplier for shift_s / shift_t (a power of two, so exactly the old divide / multiply)
let TC_TS: double[8];
let TC_MAXS: int[8];                         // clamp limits (-1 = none)
let TC_MAXT: int[8];
let TC_CLS: int[8];                          // 1 = clamp in s / t
let TC_CLT: int[8];
let TC_MIRS: int[8];                         // 1 = mirror in s / t
let TC_MIRT: int[8];
let TC_MKS: int[8];                          // 1 << mask (0 = no masking)
let TC_MKT: int[8];
let TC_BASE: int[8];                         // TMEM byte address of the tile / bytes per line
let TC_LINE: int[8];
let TC_CLASS: int[8];                        // texel decoder: 0 CI4, 1 IA4, 2 I4, 3 CI8, 4 IA8, 5 I8, 6 IA16, 7 I16, 8 CI16, 9 RGBA16, 10 RGBA32

function rdpTileCache1(t: int) => void {
    TC_SL[t] = (RDP_TSL[t] as double) / 4.0;
    TC_TL[t] = (RDP_TTL[t] as double) / 4.0;
    let shs: int = RDP_TFS[t];
    TC_SS[t] = 1.0;
    if (shs > 0 && shs <= 10) { TC_SS[t] = 1.0 / ((1 << shs) as double); }
    if (shs > 10) { TC_SS[t] = ((1 << (16 - shs)) as double); }
    let sht: int = RDP_TFT[t];
    TC_TS[t] = 1.0;
    if (sht > 0 && sht <= 10) { TC_TS[t] = 1.0 / ((1 << sht) as double); }
    if (sht > 10) { TC_TS[t] = ((1 << (16 - sht)) as double); }
    TC_MAXS[t] = -1;
    TC_MAXT[t] = -1;
    if (RDP_TSH[t] > 0 || RDP_TSL[t] > 0) { TC_MAXS[t] = ((RDP_TSH[t] - RDP_TSL[t]) >> 2); }
    if (RDP_TTH[t] > 0 || RDP_TTL[t] > 0) { TC_MAXT[t] = ((RDP_TTH[t] - RDP_TTL[t]) >> 2); }
    let cms: int = RDP_TCMS[t];
    TC_CLS[t] = 0;
    if ((cms & 2) != 0) { TC_CLS[t] = 1; }
    TC_MIRS[t] = cms & 1;
    let mks: int = RDP_TMS[t] & 15;
    TC_MKS[t] = 0;
    if (mks > 0) { TC_MKS[t] = 1 << mks; }
    let cmt: int = RDP_TCMT[t];
    TC_CLT[t] = 0;
    if ((cmt & 2) != 0) { TC_CLT[t] = 1; }
    TC_MIRT[t] = cmt & 1;
    let mkt: int = RDP_TMT[t] & 15;
    TC_MKT[t] = 0;
    if (mkt > 0) { TC_MKT[t] = 1 << mkt; }
    TC_BASE[t] = RDP_TTMEM[t] * 8;
    TC_LINE[t] = RDP_TLINE[t] * 8;
    let fmt: int = RDP_TFMT[t];
    let siz: int = RDP_TSIZ[t];
    let tlon: bool = (RDP_OMH & 32768) != 0;
    let cl: int = 9;
    if (siz == 0) {
        if (fmt == 2 && tlon) { cl = 0; } else if (fmt == 3) { cl = 1; } else { cl = 2; }
    } else if (siz == 1) {
        if (fmt == 2 && tlon) { cl = 3; } else if (fmt == 3) { cl = 4; } else { cl = 5; }
    } else if (siz == 2) {
        if (fmt == 3) { cl = 6; } else if (fmt == 4) { cl = 7; } else if (fmt == 2 && tlon) { cl = 8; } else { cl = 9; }
    } else { cl = 10; }
    TC_CLASS[t] = cl;
}
function rdpTileCache(tile: int) => void {
    rdpTileCache1(tile & 7);
    rdpTileCache1((tile + 1) & 7);
}

// Samples the tile at (sc, tc) and stores r g b a (0..255) into CBT[dst .. dst + 3] (dst = 4 TEXEL0 row, 8 TEXEL1 row).
function rdpTexel(tile: int, sc: double, tc: double, dst: int) => void {
    let fx: double = sc * TC_SS[tile] - TC_SL[tile];
    let sx: int = (fx as int);
    if ((sx as double) > fx) { sx = sx - 1; }                // floor
    let fy: double = tc * TC_TS[tile] - TC_TL[tile];
    let ty: int = (fy as int);
    if ((ty as double) > fy) { ty = ty - 1; }
    if (TC_CLS[tile] != 0) {
        if (sx < 0) { sx = 0; }
        let mxs: int = TC_MAXS[tile];
        if (mxs >= 0 && sx > mxs) { sx = mxs; }
    } else {
        let ms: int = TC_MKS[tile];
        if (ms > 0) {
            if (TC_MIRS[tile] != 0 && (sx & ms) != 0) { sx = ~sx; }
            sx = sx & (ms - 1);
        }
    }
    if (TC_CLT[tile] != 0) {
        if (ty < 0) { ty = 0; }
        let mxt: int = TC_MAXT[tile];
        if (mxt >= 0 && ty > mxt) { ty = mxt; }
    } else {
        let mt: int = TC_MKT[tile];
        if (mt > 0) {
            if (TC_MIRT[tile] != 0 && (ty & mt) != 0) { ty = ~ty; }
            ty = ty & (mt - 1);
        }
    }
    let cls: int = TC_CLASS[tile];
    let base: int = TC_BASE[tile] + ty * TC_LINE[tile];
    let swz: int = (ty & 1) * 4;
    if (cls == 9) {                                          // RGBA16
        let o9: int = ((base + sx * 2) ^ swz) & 4095;
        let p9: int = ((RDP_TMEM[o9] as int) << 8) | (RDP_TMEM[o9 + 1] as int);
        let rr: int = (p9 >> 11) & 31;
        let gg: int = (p9 >> 6) & 31;
        let bb: int = (p9 >> 1) & 31;
        CBT[dst] = (((rr << 3) | (rr >> 2)) as double);
        CBT[dst + 1] = (((gg << 3) | (gg >> 2)) as double);
        CBT[dst + 2] = (((bb << 3) | (bb >> 2)) as double);
        CBT[dst + 3] = (((p9 & 1) * 255) as double);
    } else if (cls == 3) {                                   // CI8
        let ix3: int = (RDP_TMEM[((base + sx) ^ swz) & 4095] as int);
        CBT[dst] = RDP_TLR[ix3]; CBT[dst + 1] = RDP_TLG[ix3]; CBT[dst + 2] = RDP_TLB[ix3]; CBT[dst + 3] = RDP_TLA[ix3];
    } else if (cls == 0) {                                   // CI4
        let by0: int = (RDP_TMEM[((base + (sx >> 1)) ^ swz) & 4095] as int);
        let nb0: int = by0 & 15;
        if ((sx & 1) == 0) { nb0 = by0 >> 4; }
        let ix0: int = RDP_TPAL[tile] * 16 + nb0;
        CBT[dst] = RDP_TLR[ix0]; CBT[dst + 1] = RDP_TLG[ix0]; CBT[dst + 2] = RDP_TLB[ix0]; CBT[dst + 3] = RDP_TLA[ix0];
    } else if (cls == 5) {                                   // I8
        let v5: double = ((RDP_TMEM[((base + sx) ^ swz) & 4095] as int) as double);
        CBT[dst] = v5; CBT[dst + 1] = v5; CBT[dst + 2] = v5; CBT[dst + 3] = v5;
    } else if (cls == 4) {                                   // IA8
        let by4: int = (RDP_TMEM[((base + sx) ^ swz) & 4095] as int);
        let i4: double = (((by4 >> 4) * 17) as double);
        CBT[dst] = i4; CBT[dst + 1] = i4; CBT[dst + 2] = i4; CBT[dst + 3] = (((by4 & 15) * 17) as double);
    } else if (cls == 2) {                                   // I4
        let by2: int = (RDP_TMEM[((base + (sx >> 1)) ^ swz) & 4095] as int);
        let nb2: int = by2 & 15;
        if ((sx & 1) == 0) { nb2 = by2 >> 4; }
        let v2: double = ((nb2 * 17) as double);
        CBT[dst] = v2; CBT[dst + 1] = v2; CBT[dst + 2] = v2; CBT[dst + 3] = v2;
    } else if (cls == 1) {                                   // IA4
        let by1: int = (RDP_TMEM[((base + (sx >> 1)) ^ swz) & 4095] as int);
        let nb1: int = by1 & 15;
        if ((sx & 1) == 0) { nb1 = by1 >> 4; }
        let i1: double = ((((nb1 >> 1) * 255) / 7) as double);
        CBT[dst] = i1; CBT[dst + 1] = i1; CBT[dst + 2] = i1; CBT[dst + 3] = (((nb1 & 1) * 255) as double);
    } else if (cls == 6) {                                   // IA16
        let o6: int = ((base + sx * 2) ^ swz) & 4095;
        let i6: double = ((RDP_TMEM[o6] as int) as double);
        CBT[dst] = i6; CBT[dst + 1] = i6; CBT[dst + 2] = i6; CBT[dst + 3] = ((RDP_TMEM[o6 + 1] as int) as double);
    } else if (cls == 7) {                                   // I16 (hi byte)
        let o7: int = ((base + sx * 2) ^ swz) & 4095;
        let i7: double = ((RDP_TMEM[o7] as int) as double);
        CBT[dst] = i7; CBT[dst + 1] = i7; CBT[dst + 2] = i7; CBT[dst + 3] = i7;
    } else if (cls == 8) {                                   // CI16 (low byte indexes the palette)
        let o8: int = ((base + sx * 2) ^ swz) & 4095;
        let ix8: int = (RDP_TMEM[o8 + 1] as int);
        CBT[dst] = RDP_TLR[ix8]; CBT[dst + 1] = RDP_TLG[ix8]; CBT[dst + 2] = RDP_TLB[ix8]; CBT[dst + 3] = RDP_TLA[ix8];
    } else {                                                 // RGBA32: RG in the low 2KB, BA in the high 2KB
        let oa: int = ((base + sx * 2) ^ swz) & 2047;
        CBT[dst] = ((RDP_TMEM[oa] as int) as double);
        CBT[dst + 1] = ((RDP_TMEM[oa + 1] as int) as double);
        CBT[dst + 2] = ((RDP_TMEM[oa + 2048] as int) as double);
        CBT[dst + 3] = ((RDP_TMEM[oa + 2049] as int) as double);
    }
}

// ---------------------------------------------------------------- colour combiner
// Every selector is resolved once (rdpCbSlots) to a table index + a per-channel stride (0 = always the same entry, e.g. an alpha used as the C factor),
// so the per pixel work is plain array reads. Cycle 1 sees TEXEL0 / TEXEL1 swapped: that swap is folded into the slot tables (rdpSw).
function rdpCbStatic() => void {
    for (let i: int = 0; i < 4; i = i + 1) {
        CBT[12 + i] = RDP_PRIMC[i] as double;
        CBT[20 + i] = RDP_ENVC[i] as double;
        CBT[24 + i] = 255.0;
        CBT[28 + i] = 0.0;
        CBT[32 + i] = RDP_PRIMLOD as double;
    }
}

function rdpCbRow(code: int) => int {                     // plain source rows 0..5, 6 = 255, anything else = 0
    if (code <= 6) { return code; }
    return 7;
}

function rdpSw(code: int, c: int) => int {                // second cycle: TEXEL0 <-> TEXEL1
    if (c == 1) {
        if (code == 1) { return 2; }
        if (code == 2) { return 1; }
    }
    return code;
}

function rdpCbSlots() => void {
    for (let c: int = 0; c < 2; c = c + 1) {
        let k: int = c * 8;
        let ca: int = rdpSw(RDP_CK[k], c);
        let cb: int = rdpSw(RDP_CK[k + 1], c);
        let cc: int = rdpSw(RDP_CK[k + 2], c);
        let cd: int = rdpSw(RDP_CK[k + 3], c);
        if (c == 1) {
            if (cc == 8) { cc = 9; } else if (cc == 9) { cc = 8; }
        }
        RDP_CBI[k] = rdpCbRow(ca) * 4; RDP_CBS[k] = 1;
        if (cb >= 6) { RDP_CBI[k + 1] = 28; } else { RDP_CBI[k + 1] = cb * 4; }
        RDP_CBS[k + 1] = 1;
        RDP_CBI[k + 3] = rdpCbRow(cd) * 4; RDP_CBS[k + 3] = 1;
        RDP_CBS[k + 2] = 1;
        if (cc <= 5) { RDP_CBI[k + 2] = cc * 4; }
        else {
            RDP_CBS[k + 2] = 0;
            if (cc == 7) { RDP_CBI[k + 2] = 3; }
            else if (cc == 8) { RDP_CBI[k + 2] = 7; }
            else if (cc == 9) { RDP_CBI[k + 2] = 11; }
            else if (cc == 10) { RDP_CBI[k + 2] = 15; }
            else if (cc == 11) { RDP_CBI[k + 2] = 19; }
            else if (cc == 12) { RDP_CBI[k + 2] = 23; }
            else if (cc == 14) { RDP_CBI[k + 2] = 32; }
            else { RDP_CBI[k + 2] = 28; }
        }
        for (let j: int = 4; j < 8; j = j + 1) {               // alpha slots: always the alpha entry of a row
            let code: int = rdpSw(RDP_CK[k + j], c);
            RDP_CBS[k + j] = 0;
            if (j == 6) {
                if (code >= 1 && code <= 5) { RDP_CBI[k + j] = code * 4 + 3; }
                else if (code == 6) { RDP_CBI[k + j] = 32; }
                else { RDP_CBI[k + j] = 28; }
            } else {
                if (code <= 5) { RDP_CBI[k + j] = code * 4 + 3; }
                else if (code == 6) { RDP_CBI[k + j] = 27; }
                else { RDP_CBI[k + j] = 28; }
            }
        }
    }
    rdpCbStatic();
}

function rdpCbCycle(k: int) => void {                     // k = 0 (cycle 0) or 8 (cycle 1). Result in CB_COMB.
    let ia: int = RDP_CBI[k];
    let ib: int = RDP_CBI[k + 1];
    let ic: int = RDP_CBI[k + 2];
    let id: int = RDP_CBI[k + 3];
    let sc: int = RDP_CBS[k + 2];
    let v0: double = (CBT[ia] - CBT[ib]) * CBT[ic] * RDP_K255 + CBT[id];
    let v1: double = (CBT[ia + 1] - CBT[ib + 1]) * CBT[ic + sc] * RDP_K255 + CBT[id + 1];
    let v2: double = (CBT[ia + 2] - CBT[ib + 2]) * CBT[ic + sc + sc] * RDP_K255 + CBT[id + 2];
    let va: double = (CBT[RDP_CBI[k + 4]] - CBT[RDP_CBI[k + 5]]) * CBT[RDP_CBI[k + 6]] * RDP_K255 + CBT[RDP_CBI[k + 7]];
    if (v0 < 0.0) { v0 = 0.0; }
    if (v0 > 255.0) { v0 = 255.0; }
    if (v1 < 0.0) { v1 = 0.0; }
    if (v1 > 255.0) { v1 = 255.0; }
    if (v2 < 0.0) { v2 = 0.0; }
    if (v2 > 255.0) { v2 = 255.0; }
    if (va < 0.0) { va = 0.0; }
    if (va > 255.0) { va = 255.0; }
    CB_COMB[0] = v0; CB_COMB[1] = v1; CB_COMB[2] = v2; CB_COMB[3] = va;
}

// inputs: CBT rows 1 / 2 (texels, written by rdpTexel) and row 4 (shade). Result in CB_COMB.
function rdpCombine() => void {
    if (RDP_CYCLE == 1) {
        CBT[0] = 0.0; CBT[1] = 0.0; CBT[2] = 0.0; CBT[3] = 0.0;
        rdpCbCycle(0);
        CBT[0] = CB_COMB[0]; CBT[1] = CB_COMB[1]; CBT[2] = CB_COMB[2]; CBT[3] = CB_COMB[3];   // COMBINED of cycle 1 = result of cycle 0
        rdpCbCycle(8);
    } else {
        rdpCbCycle(0);
    }
}

// does the cycle at selector base k read the texel with source code src (ac = its code as "texel alpha" in the RGB C slot)?
function rdpCbReads(k: int, src: int, ac: int) => bool {
    if (RDP_CK[k] == src || RDP_CK[k + 1] == src || RDP_CK[k + 3] == src) { return true; }
    if (RDP_CK[k + 2] == src || RDP_CK[k + 2] == ac) { return true; }
    return RDP_CK[k + 4] == src || RDP_CK[k + 5] == src || RDP_CK[k + 6] == src || RDP_CK[k + 7] == src;
}

// does the cycle at selector base k read the shade colour (code 4, or 11 = shade alpha in the RGB C slot)?
function rdpCbShade(k: int) => bool {
    if (RDP_CK[k] == 4 || RDP_CK[k + 1] == 4 || RDP_CK[k + 3] == 4) { return true; }
    if (RDP_CK[k + 2] == 4 || RDP_CK[k + 2] == 11) { return true; }
    return RDP_CK[k + 4] == 4 || RDP_CK[k + 5] == 4 || RDP_CK[k + 6] == 4 || RDP_CK[k + 7] == 4;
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
    RDP_CS0 = rdpCbShade(0);
    RDP_CS1 = rdpCbShade(8);
    RDP_CBTEX = RDP_C0T0 || RDP_C0T1 || RDP_C1T0 || RDP_C1T1;
    rdpCbSlots();
}

// Derived per draw state. Called at the start of every triangle / texture rectangle / fill rectangle (cheap: ~100 operations).
function rdpPrep() => void {
    RDP_ACMP = (RDP_OML & 3) == 1;
    RDP_ACTH = (RDP_BLENDC[3] as double);
    RDP_BLEND = ((RDP_OML & 16384) != 0) && (RDP_CYCLE < 2);
    RDP_NT0 = RDP_C0T0;
    RDP_NT1 = RDP_C0T1;
    if (RDP_CYCLE == 1) {
        RDP_NT0 = RDP_NT0 || RDP_C1T1;                       // cycle 1 sees the two swapped
        RDP_NT1 = RDP_NT1 || RDP_C1T0;
    }
    RDP_NSHD = RDP_CS0 || (RDP_CYCLE == 1 && RDP_CS1);
    RDP_CBTEX = RDP_NT0 || RDP_NT1;
    if ((RDP_OMH & 32768) != 0) {
        let ty: int = 0;
        if ((RDP_OMH & 16384) != 0) { ty = 1; }
        if (RDP_TLDIRTY || ty != RDP_TLTYPE) { rdpTlutBuild(ty); }
    }
}

// ---------------------------------------------------------------- per pixel: alpha compare, Z update, blend, write. CB_COMB holds the final colour.
// fo = byte offset of the pixel in the colour image, zo = byte offset in the Z image or < 0 (no Z update), zi = new Z. The callers have range checked their scanline and
// done the Z compare already.
function rdpPlot(fo: int, zo: int, zi: int) => void {
    let a: double = CB_COMB[3];
    if (RDP_ACMP && a < RDP_ACTH) { return; }                // alpha compare against the blend colour alpha
    if (zo >= 0) {
        N64_RDRAM[zo] = (zi >> 8) as u8;
        N64_RDRAM[zo + 1] = (zi & 255) as u8;
    }
    let r: double = CB_COMB[0];
    let g: double = CB_COMB[1];
    let b: double = CB_COMB[2];
    if (RDP_CI_SIZE == 2) {
        if (RDP_BLEND) {                                     // force blend: cc * a + framebuffer * (1 - a)
            let q: int = ((N64_RDRAM[fo] as int) << 8) | (N64_RDRAM[fo + 1] as int);
            let k: double = a * RDP_K255;
            let ik: double = 1.0 - k;
            let fr: int = (q >> 11) & 31;
            let fg: int = (q >> 6) & 31;
            let fb: int = (q >> 1) & 31;
            r = r * k + (((fr << 3) | (fr >> 2)) as double) * ik;
            g = g * k + (((fg << 3) | (fg >> 2)) as double) * ik;
            b = b * k + (((fb << 3) | (fb >> 2)) as double) * ik;
            a = 255.0;
        }
        let p: int = (((r as int) >> 3) << 11) | (((g as int) >> 3) << 6) | (((b as int) >> 3) << 1);
        if ((a as int) >= 128) { p = p | 1; }
        N64_RDRAM[fo] = (p >> 8) as u8;
        N64_RDRAM[fo + 1] = (p & 255) as u8;
    } else {
        if (RDP_BLEND) {
            let k2: double = a * RDP_K255;
            let ik2: double = 1.0 - k2;
            r = r * k2 + ((N64_RDRAM[fo] as int) as double) * ik2;
            g = g * k2 + ((N64_RDRAM[fo + 1] as int) as double) * ik2;
            b = b * k2 + ((N64_RDRAM[fo + 2] as int) as double) * ik2;
            a = 255.0;
        }
        N64_RDRAM[fo] = (r as int) as u8;
        N64_RDRAM[fo + 1] = (g as int) as u8;
        N64_RDRAM[fo + 2] = (b as int) as u8;
        N64_RDRAM[fo + 3] = (a as int) as u8;
    }
}

// ---------------------------------------------------------------- fill rect
// cnt pixels starting at pixel column x0 (only its parity matters) at byte offset o; even pixels use fa fb, odd pixels fc fd
function rdpFillRow16(o: int, x0: int, cnt: int, fa: u8, fb: u8, fc: u8, fd: u8) => void {
    let p: int = o;
    let n: int = cnt;
    if ((x0 & 1) != 0 && n > 0) {
        N64_RDRAM[p] = fc; N64_RDRAM[p + 1] = fd;
        p = p + 2;
        n = n - 1;
    }
    while (n >= 4) {
        N64_RDRAM[p] = fa; N64_RDRAM[p + 1] = fb; N64_RDRAM[p + 2] = fc; N64_RDRAM[p + 3] = fd;
        N64_RDRAM[p + 4] = fa; N64_RDRAM[p + 5] = fb; N64_RDRAM[p + 6] = fc; N64_RDRAM[p + 7] = fd;
        p = p + 8;
        n = n - 4;
    }
    if (n >= 2) {
        N64_RDRAM[p] = fa; N64_RDRAM[p + 1] = fb; N64_RDRAM[p + 2] = fc; N64_RDRAM[p + 3] = fd;
        p = p + 4;
        n = n - 2;
    }
    if (n >= 1) { N64_RDRAM[p] = fa; N64_RDRAM[p + 1] = fb; }
}

function rdpFillRow32(o: int, cnt: int, ga: u8, gb: u8, gc: u8, gd: u8) => void {
    let p: int = o;
    let n: int = cnt;
    while (n >= 2) {
        N64_RDRAM[p] = ga; N64_RDRAM[p + 1] = gb; N64_RDRAM[p + 2] = gc; N64_RDRAM[p + 3] = gd;
        N64_RDRAM[p + 4] = ga; N64_RDRAM[p + 5] = gb; N64_RDRAM[p + 6] = gc; N64_RDRAM[p + 7] = gd;
        p = p + 8;
        n = n - 2;
    }
    if (n >= 1) { N64_RDRAM[p] = ga; N64_RDRAM[p + 1] = gb; N64_RDRAM[p + 2] = gc; N64_RDRAM[p + 3] = gd; }
}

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
    if (x1 <= x0 || y1 <= y0) { return; }
    RDP_ST_FIL = RDP_ST_FIL + (x1 - x0) * (y1 - y0);
    let cia: int = (RDP_CI_ADDR as int);
    let cw: int = RDP_CI_WIDTH;
    let cnt: int = x1 - x0;
    if (RDP_CYCLE < 2) {                                   // 1 / 2 cycle: flat rectangle through the combiner (prim colour etc.)
        if (RDP_CI_SIZE != 2 && RDP_CI_SIZE != 3) { return; }
        rdpPrep();
        for (let i: int = 0; i < 4; i = i + 1) { CBT[4 + i] = 255.0; CBT[8 + i] = 255.0; CBT[16 + i] = 255.0; }
        rdpCombine();
        if (RDP_ACMP && CB_COMB[3] < RDP_ACTH) { return; }  // constant alpha: the whole rectangle fails the alpha compare
        let ppx: int = 2;
        if (RDP_CI_SIZE == 3) { ppx = 4; }
        if (!RDP_BLEND) {                                  // opaque: one constant colour
            let ri: int = (CB_COMB[0] as int);
            let gi: int = (CB_COMB[1] as int);
            let bi: int = (CB_COMB[2] as int);
            let ai: int = (CB_COMB[3] as int);
            if (RDP_CI_SIZE == 2) {
                let pf: int = ((ri >> 3) << 11) | ((gi >> 3) << 6) | ((bi >> 3) << 1);
                if (ai >= 128) { pf = pf | 1; }
                let hi: u8 = (pf >> 8) as u8;
                let lo: u8 = (pf & 255) as u8;
                for (let y: int = y0; y < y1; y = y + 1) {
                    let o: int = cia + (y * cw + x0) * 2;
                    if (o >= 0 && o + cnt * 2 <= N64_RDRAM_SIZE) { rdpFillRow16(o, x0, cnt, hi, lo, hi, lo); }
                }
            } else {
                let ra: u8 = ri as u8;
                let rb: u8 = gi as u8;
                let rc: u8 = bi as u8;
                let rd: u8 = ai as u8;
                for (let y2: int = y0; y2 < y1; y2 = y2 + 1) {
                    let o2: int = cia + (y2 * cw + x0) * 4;
                    if (o2 >= 0 && o2 + cnt * 4 <= N64_RDRAM_SIZE) { rdpFillRow32(o2, cnt, ra, rb, rc, rd); }
                }
            }
            return;
        }
        for (let y3: int = y0; y3 < y1; y3 = y3 + 1) {      // blended: needs the framebuffer pixel by pixel
            let o3: int = cia + (y3 * cw + x0) * ppx;
            if (o3 >= 0 && o3 + cnt * ppx <= N64_RDRAM_SIZE) {
                for (let x: int = 0; x < cnt; x = x + 1) { rdpPlot(o3 + x * ppx, 0 - 1, 0); }
            }
        }
        return;
    }
    if (RDP_CI_SIZE == 2) {
        let fa: u8 = ((RDP_FILL >> 24) & 255) as u8;
        let fb: u8 = ((RDP_FILL >> 16) & 255) as u8;
        let fc: u8 = ((RDP_FILL >> 8) & 255) as u8;
        let fd: u8 = (RDP_FILL & 255) as u8;
        for (let y4: int = y0; y4 < y1; y4 = y4 + 1) {
            let o4: int = cia + (y4 * cw + x0) * 2;
            if (o4 >= 0 && o4 + cnt * 2 <= N64_RDRAM_SIZE) { rdpFillRow16(o4, x0, cnt, fa, fb, fc, fd); }
        }
    } else if (RDP_CI_SIZE == 3) {
        let ga: u8 = ((RDP_FILL >> 24) & 255) as u8;
        let gb: u8 = ((RDP_FILL >> 16) & 255) as u8;
        let gc: u8 = ((RDP_FILL >> 8) & 255) as u8;
        let gd: u8 = (RDP_FILL & 255) as u8;
        for (let y5: int = y0; y5 < y1; y5 = y5 + 1) {
            let o5: int = cia + (y5 * cw + x0) * 4;
            if (o5 >= 0 && o5 + cnt * 4 <= N64_RDRAM_SIZE) { rdpFillRow32(o5, cnt, ga, gb, gc, gd); }
        }
    } else {
        n64Note(5, "FILL_RECTANGLE into an 8 bit / 4 bit colour image is not written (n64/n64_rdp.os rdpFillRect)");
    }
}

// ---------------------------------------------------------------- texture rectangle. st = s10.5 s | t, dd = s5.10 dsdx | dtdy (the two RDPHALF words the display list code merged)
function rdpTexRect(w0: i64, w1: i64, st: i64, dd: i64, flip: bool) => void {
    if (RDP_CI_SIZE != 2 && RDP_CI_SIZE != 3) { return; }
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
    if (x1 <= x0 || y1 <= y0) { return; }
    RDP_ST_TXR = RDP_ST_TXR + (x1 - x0) * (y1 - y0);
    rdpPrep();
    rdpTileCache(tile);
    let tile1: int = (tile + 1) & 7;
    let nt0: bool = RDP_NT0;
    let nt1: bool = RDP_NT1;
    let ppx: int = 2;
    if (RDP_CI_SIZE == 3) { ppx = 4; }
    let fia: int = (RDP_CI_ADDR as int);
    let cw: int = RDP_CI_WIDTH;
    let alphaTest: bool = (RDP_OML & 1) != 0;
    if (!copy) {
        CBT[16] = 255.0; CBT[17] = 255.0; CBT[18] = 255.0; CBT[19] = 255.0;
    }
    for (let y: int = y0; y < y1; y = y + 1) {
        let frow: int = fia + y * cw * ppx;
        if (frow + x0 * ppx >= 0 && frow + x1 * ppx <= N64_RDRAM_SIZE) {
            let rowS: double = 0.0;
            let rowT: double = 0.0;
            if (flip) { rowS = s0 + ((y - by0) as double) * dsdx; } else { rowT = t0 + ((y - by0) as double) * dtdy; }
            for (let x: int = x0; x < x1; x = x + 1) {
                let sc: double = rowS;
                let tc: double = rowT;
                if (flip) { tc = t0 + ((x - bx0) as double) * dtdy; } else { sc = s0 + ((x - bx0) as double) * dsdx; }
                let fo: int = frow + x * ppx;
                if (copy) {
                    rdpTexel(tile, sc, tc, 4);
                    if (!alphaTest || CBT[7] >= 128.0) {
                        if (ppx == 2) {
                            let p: int = (((CBT[4] as int) >> 3) << 11) | (((CBT[5] as int) >> 3) << 6) | (((CBT[6] as int) >> 3) << 1);
                            if ((CBT[7] as int) >= 128) { p = p | 1; }
                            N64_RDRAM[fo] = (p >> 8) as u8;
                            N64_RDRAM[fo + 1] = (p & 255) as u8;
                        } else {
                            N64_RDRAM[fo] = (CBT[4] as int) as u8;
                            N64_RDRAM[fo + 1] = (CBT[5] as int) as u8;
                            N64_RDRAM[fo + 2] = (CBT[6] as int) as u8;
                            N64_RDRAM[fo + 3] = (CBT[7] as int) as u8;
                        }
                    }
                } else {
                    if (nt1) { rdpTexel(tile1, sc, tc, 8); }
                    if (nt0) { rdpTexel(tile, sc, tc, 4); }
                    rdpCombine();
                    rdpPlot(fo, 0 - 1, 0);
                }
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
    if (RDP_CI_SIZE != 2 && RDP_CI_SIZE != 3) { return; }
    let X0: double = TR_X[0]; let X1: double = TR_X[1]; let X2: double = TR_X[2];
    let Y0: double = TR_Y[0]; let Y1: double = TR_Y[1]; let Y2: double = TR_Y[2];
    let area: double = (X1 - X0) * (Y2 - Y0) - (Y1 - Y0) * (X2 - X0);
    if (area == 0.0) { return; }
    let minx: double = X0; let maxx: double = X0;
    let miny: double = Y0; let maxy: double = Y0;
    if (X1 < minx) { minx = X1; }
    if (X1 > maxx) { maxx = X1; }
    if (Y1 < miny) { miny = Y1; }
    if (Y1 > maxy) { maxy = Y1; }
    if (X2 < minx) { minx = X2; }
    if (X2 > maxx) { maxx = X2; }
    if (Y2 < miny) { miny = Y2; }
    if (Y2 > maxy) { maxy = Y2; }
    let x0: int = rdpFloorI(minx);
    let x1: int = rdpFloorI(maxx) + 1;
    let y0: int = rdpFloorI(miny);
    let y1: int = rdpFloorI(maxy) + 1;
    if (x0 < RDP_SX0) { x0 = RDP_SX0; }
    if (y0 < RDP_SY0) { y0 = RDP_SY0; }
    if (x1 > RDP_SX1) { x1 = RDP_SX1; }
    if (y1 > RDP_SY1) { y1 = RDP_SY1; }
    if (x0 >= x1 || y0 >= y1) { return; }
    rdpPrep();
    let inv: double = 1.0 / area;
    let tile: int = RDP_TRI_TILE & 7;
    let tile1: int = (tile + 1) & 7;
    let tex: bool = RDP_CBTEX;
    let nt0: bool = RDP_NT0;
    let nt1: bool = RDP_NT1;
    let nshd: bool = RDP_NSHD;
    if (tex) { rdpTileCache(tile); }
    let d0: double = (Y1 - Y2) * inv;                          // change of l0 / l1 per pixel in x
    let d1: double = (Y2 - Y0) * inv;
    // plane gradients: value = v2 + l0 * (v0 - v2) + l1 * (v1 - v2), so per pixel it changes by dvx = d0 * (v0 - v2) + d1 * (v1 - v2)
    let z2: double = TR_Z[2];
    let zA: double = TR_Z[0] - z2;
    let zB: double = TR_Z[1] - z2;
    let dzx: double = d0 * zA + d1 * zB;
    let r2: double = TR_R[2]; let rA: double = TR_R[0] - r2; let rB: double = TR_R[1] - r2; let drx: double = d0 * rA + d1 * rB;
    let g2: double = TR_G[2]; let gA: double = TR_G[0] - g2; let gB: double = TR_G[1] - g2; let dgx: double = d0 * gA + d1 * gB;
    let b2: double = TR_B[2]; let bA: double = TR_B[0] - b2; let bB: double = TR_B[1] - b2; let dbx: double = d0 * bA + d1 * bB;
    let a2: double = TR_A[2]; let aA: double = TR_A[0] - a2; let aB: double = TR_A[1] - a2; let dax: double = d0 * aA + d1 * aB;
    let w2: double = TR_IW[2]; let wA: double = TR_IW[0] - w2; let wB: double = TR_IW[1] - w2; let dwx: double = d0 * wA + d1 * wB;
    let s2: double = TR_S[2]; let sA: double = TR_S[0] - s2; let sB: double = TR_S[1] - s2; let dsx: double = d0 * sA + d1 * sB;
    let t2: double = TR_T[2]; let tA: double = TR_T[0] - t2; let tB: double = TR_T[1] - t2; let dtx: double = d0 * tA + d1 * tB;
    let ppx: int = 2;
    if (RDP_CI_SIZE == 3) { ppx = 4; }
    let fia: int = (RDP_CI_ADDR as int);
    let zia: int = (RDP_ZI_ADDR as int);
    let zcmp: bool = (RDP_ZI_ADDR != 0) && ((RDP_OML & 16) != 0);
    let zupd: bool = (RDP_ZI_ADDR != 0) && ((RDP_OML & 32) != 0);
    let zon: bool = zcmp || zupd;
    let cw: int = RDP_CI_WIDTH;
    let npix: int = 0;
    for (let y: int = y0; y < y1; y = y + 1) {
        let py: double = (y as double) + 0.5;
        let sx0: double = (x0 as double) + 0.5;
        let a0: double = ((X2 - X1) * (py - Y1) - (Y2 - Y1) * (sx0 - X1)) * inv;
        let a1: double = ((X0 - X2) * (py - Y2) - (Y0 - Y2) * (sx0 - X2)) * inv;
        RDP_SPA = x0; RDP_SPB = x1;
        rdpSpan(a0, d0, x0);
        rdpSpan(a1, d1, x0);
        rdpSpan(1.0 - a0 - a1, 0.0 - d0 - d1, x0);
        let spa: int = RDP_SPA;
        let spb: int = RDP_SPB;
        if (spb > spa) {
            let frow: int = fia + y * cw * ppx;
            let zrow: int = zia + y * cw * 2;
            let okr: bool = (frow + spa * ppx >= 0) && (frow + spb * ppx <= N64_RDRAM_SIZE);
            if (zon) { okr = okr && (zrow + spa * 2 >= 0) && (zrow + spb * 2 <= N64_RDRAM_SIZE); }
            if (okr) {
                let dxs: double = ((spa - x0) as double);
                let l0: double = a0 + dxs * d0;                // the weights change linearly with x: step them instead of re-evaluating the edges
                let l1: double = a1 + dxs * d1;
                let zf: double = z2 + l0 * zA + l1 * zB;
                let rr: double = 0.0; let gg: double = 0.0; let bb: double = 0.0; let aa: double = 0.0;
                if (nshd) {
                    rr = r2 + l0 * rA + l1 * rB;
                    gg = g2 + l0 * gA + l1 * gB;
                    bb = b2 + l0 * bA + l1 * bB;
                    aa = a2 + l0 * aA + l1 * aB;
                }
                let iwv: double = 0.0; let sv: double = 0.0; let tv: double = 0.0;
                if (tex) {
                    iwv = w2 + l0 * wA + l1 * wB;
                    sv = s2 + l0 * sA + l1 * sB;
                    tv = t2 + l0 * tA + l1 * tB;
                }
                for (let x: int = spa; x < spb; x = x + 1) {
                    let l2: double = 1.0 - l0 - l1;
                    if (l0 >= 0.0 && l1 >= 0.0 && l2 >= 0.0) {
                        let go: bool = true;
                        let zi: int = 0;
                        let zo: int = 0 - 1;
                        if (zon) {
                            zi = (zf as int);
                            if (zi < 0) { zi = 0; }
                            if (zi > 65535) { zi = 65535; }
                            let zp: int = zrow + x * 2;
                            if (zcmp) {                        // early Z test saves the texture work
                                let old: int = ((N64_RDRAM[zp] as int) << 8) | (N64_RDRAM[zp + 1] as int);
                                if (zi > old) { go = false; }
                            }
                            if (zupd) { zo = zp; }
                        }
                        if (go) {
                            if (nshd) { CBT[16] = rr; CBT[17] = gg; CBT[18] = bb; CBT[19] = aa; }
                            if (tex) {
                                let iw: double = iwv;
                                if (iw < 0.0000001) { iw = 0.0000001; }
                                let rc: double = 1.0 / iw;
                                let sc: double = sv * rc;
                                let tc: double = tv * rc;
                                if (nt1) { rdpTexel(tile1, sc, tc, 8); }
                                if (nt0) { rdpTexel(tile, sc, tc, 4); }
                            }
                            rdpCombine();
                            rdpPlot(frow + x * ppx, zo, zi);
                            npix = npix + 1;
                        }
                    }
                    l0 = l0 + d0;
                    l1 = l1 + d1;
                    zf = zf + dzx;
                    if (nshd) { rr = rr + drx; gg = gg + dgx; bb = bb + dbx; aa = aa + dax; }
                    if (tex) { iwv = iwv + dwx; sv = sv + dsx; tv = tv + dtx; }
                }
            }
        }
    }
    RDP_ST_TRI = RDP_ST_TRI + 1;
    RDP_ST_PIX = RDP_ST_PIX + npix;
}

function rdpTriangleCmd(op: int, w0: i64, w1: i64) => void {
    n64Note(3, "raw RDP triangle command (0x08..0x0F) ignored: only triangles from the F3D/F3DEX/F3DEX2 HLE are drawn (n64/n64_rdp.os rdpTriangleCmd)");
}

function rdpCommand(w0: i64, w1: i64) => void {
    let op: int = ((w0 >> 24) & 63) as int;
    RDP_W0[op] = w0;
    RDP_W1[op] = w1;
    if (N64_DEBUG) { rdpDbg(op, w0, w1); }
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
        rdpCbStatic();
    } else if (op == RDP_SET_ENVCOL) {
        RDP_ENVC[0] = ((w1 >> 24) & 255) as int; RDP_ENVC[1] = ((w1 >> 16) & 255) as int; RDP_ENVC[2] = ((w1 >> 8) & 255) as int; RDP_ENVC[3] = (w1 & 255) as int;
        rdpCbStatic();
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
        if (N64_DEBUG && (RDP_FRM % 120) == 0) { rdpStatPrint(); }
        miRaise(MI_DP);
    } else if (op >= 8 && op <= 15) {
        rdpTriangleCmd(op, w0, w1);
    }
    // TEX_RECT is handled by the display list code (it has to merge the two RDPHALF words), everything else is a sync or stored state
}
