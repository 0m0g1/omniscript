// n64/n64_gfx_hle.os  High level emulation of the RSP graphics microcode: walks the display list and feeds the RDP (n64_rdp.os).
// RDP commands (ids 0xE4..0xFF) are identical in every microcode and are forwarded as they are. The GEOMETRY commands (vertices, matrices,
// triangles, lights, geometry mode) differ per microcode, so we detect which one the game uploaded (GFX_UC):
//   1 = F3D / Fast3D   (Super Mario 64, early games)      2 = F3DEX / F3DEX 1.x   3 = F3DEX2 / F3DZEX (Zelda OoT/MM, SM64 ports, later games)
//
// DONE: ucode detection, segment table, display list stack, RDP passthrough, matrices (MV stack + P), vertices (transform, directional lighting), triangles
//   (near clip, viewport, cull, hand to rdpTriangle), geometry mode, texture on/scale, other modes, lights, viewport, texture rectangles. F3DEX2 is the main target;
//   F3D / F3DEX decode paths are written from the gbi macros and are less tested.
// NOT DONE: texgen, fog, point / specular lights, G_BRANCH_Z (never branches), G_MODIFYVTX, G_CULLDL, flat shading provoking vertex, far plane clip (rejected instead).
// TODO (in this order, as the STOP messages ask for them): G_SETOTHERMODE_L/H, G_TEXTURE, G_GEOMETRYMODE, G_MOVEWORD (segments),
//   G_MTX / G_POPMTX (matrix stack, 4x4 fixed point 16.16 in two halves), G_VTX (transform with MV and P, lighting, texgen),
//   G_TRI1 / G_TRI2 / G_QUAD (clip, project to screen, send to the RDP), G_MOVEMEM (lights, viewport), G_CULLDL, G_BRANCH_Z, G_MODIFYVTX.
// Opcodes F3D:    01 MTX 03 MOVEMEM 04 VTX 06 DL B8 ENDDL B1 TRI2(EX) BF TRI1 B6 CLEARGEOMETRYMODE B7 SETGEOMETRYMODE BB TEXTURE BC MOVEWORD B4 RDPHALF_1 B3 RDPHALF_2 B9 SETOTHERMODE_L BA SETOTHERMODE_H
// Opcodes F3DEX2: 01 VTX 05 TRI1 06 TRI2 07 QUAD DA MTX D8 POPMTX D9 GEOMETRYMODE DB MOVEWORD DC MOVEMEM DE DL DF ENDDL D7 TEXTURE E2 SETOTHERMODE_L E3 SETOTHERMODE_H 03 CULLDL 04 BRANCH_Z

let GFX_UC: int = 1;
let GFX_SEG: i64[16];                        // segment base addresses (physical), set by G_MOVEWORD / G_SETSEGMENT
let GFX_STACK: i64[18];
let GFX_SP: int = 0;

function gfxHas(addr: i64, len: int, s: char*) => bool {      // does the ASCII string s occur in RDRAM[addr .. addr+len)?
    let n: int = 0;
    while (s[n] != 0) { n = n + 1; }
    let base: int = addr as int;
    if (base < 0 || base + len > N64_RDRAM_SIZE) { return false; }
    for (let i: int = 0; i + n <= len; i = i + 1) {
        let ok: bool = true;
        for (let k: int = 0; k < n && ok; k = k + 1) {
            if (N64_RDRAM[base + i + k] != (s[k] as u8)) { ok = false; }
        }
        if (ok) { return true; }
    }
    return false;
}

function gfxDetect(ucodeData: i64) => void {
    GFX_UC = 1;
    if (gfxHas(ucodeData, 2048, "F3DEX2") || gfxHas(ucodeData, 2048, "F3DZEX")) { GFX_UC = 3; }
    else if (gfxHas(ucodeData, 2048, "F3DEX")) { GFX_UC = 2; }
    let t: Str.String;
    t.append("n64 gfx ucode detected: ");
    if (GFX_UC == 1) { t.append("F3D (Fast3D)"); } else if (GFX_UC == 2) { t.append("F3DEX"); } else { t.append("F3DEX2"); }
    if (N64_DEBUG) { Console.println(t.cstr()); }
}

function gfxResolve(a: i64) => i64 {         // segmented address -> physical
    let seg: int = ((a >> 24) & 15) as int;
    return (GFX_SEG[seg] + (a & 16777215)) & 536870911;
}


let GFX_INIT: bool = false;
let GFX_MV: double[160];                     // modelview stack: 10 matrices of 16, row-major, row vectors (v' = v * M)
let GFX_MVN: int = 0;
let GFX_P: double[16];
let GFX_MP: double[16];
let GFX_TM: double[16];                      // scratch: matrix just loaded from RDRAM
let GFX_TR: double[16];                      // scratch: product
let GFX_MPDIRTY: bool = true;
let GFX_GM: i64 = 0;                         // geometry mode, raw bits
let GFX_OMH: i64 = 0;
let GFX_OML: i64 = 0;
let GFX_VPS: double[3];
let GFX_VPT: double[3];
let GFX_TSC: double = 1.0;
let GFX_TTC: double = 1.0;
let GFX_TILE: int = 0;
let GFX_NLIGHT: int = 0;
let GFX_LCOL: int[30];                       // 10 slots x r g b (slot NLIGHT = ambient)
let GFX_LDIR: int[30];
let VB_X: double[64];
let VB_Y: double[64];
let VB_Z: double[64];
let VB_W: double[64];
let VB_R: double[64];
let VB_G: double[64];
let VB_B: double[64];
let VB_A: double[64];
let VB_S: double[64];
let VB_T: double[64];
let CL: double[80];                          // clip polygon: 8 vertices x 10 channels (x y z w r g b a s t)
let CM: double[80];
let CL_N: int = 0;
let GFX_SL: int[3];
let GFX_VI: int[3];

function gfxIdent(base: int) => void {
    for (let i: int = 0; i < 16; i = i + 1) { GFX_MV[base + i] = 0.0; }
    GFX_MV[base] = 1.0; GFX_MV[base + 5] = 1.0; GFX_MV[base + 10] = 1.0; GFX_MV[base + 15] = 1.0;
}

function gfxInit() => void {
    GFX_INIT = true;
    gfxIdent(0);
    for (let i: int = 0; i < 16; i = i + 1) { GFX_P[i] = 0.0; }
    GFX_P[0] = 1.0; GFX_P[5] = 1.0; GFX_P[10] = 1.0; GFX_P[15] = 1.0;
    GFX_VPS[0] = 160.0; GFX_VPS[1] = 0.0 - 120.0; GFX_VPS[2] = 511.0;
    GFX_VPT[0] = 160.0; GFX_VPT[1] = 120.0; GFX_VPT[2] = 511.0;
    GFX_MPDIRTY = true;
}

// 4x4 fixed point matrix at physical address a (16 x s16 integer parts, then 16 x u16 fractions) -> GFX_TM
function gfxReadMtx(a: i64) => void {
    let o: int = a as int;
    if (o < 0 || o + 64 > N64_RDRAM_SIZE) { return; }
    for (let i: int = 0; i < 16; i = i + 1) {
        let ip: i64 = n64Sx16(n64Be16(N64_RDRAM, o + i * 2));
        let fr: i64 = n64Be16(N64_RDRAM, o + 32 + i * 2);
        GFX_TM[i] = (ip as double) + (fr as double) / 65536.0;
    }
}

// GFX_TR = GFX_TM * (matrix at base in GFX_MV, or GFX_P when useP)
function gfxMulTM(base: int, useP: bool) => void {
    for (let r: int = 0; r < 4; r = r + 1) {
        for (let c: int = 0; c < 4; c = c + 1) {
            let s: double = 0.0;
            for (let k: int = 0; k < 4; k = k + 1) {
                let m: double = 0.0;
                if (useP) { m = GFX_P[k * 4 + c]; } else { m = GFX_MV[base + k * 4 + c]; }
                s = s + GFX_TM[r * 4 + k] * m;
            }
            GFX_TR[r * 4 + c] = s;
        }
    }
}

function gfxMtx(w0: i64, w1: i64) => void {
    let isProj: bool = false;
    let isLoad: bool = false;
    let isPush: bool = false;
    if (GFX_UC == 3) {
        let p: int = (((w0 & 255) as int) ^ 1);
        isPush = (p & 1) != 0; isLoad = (p & 2) != 0; isProj = (p & 4) != 0;
    } else {
        let p2: int = ((w0 >> 16) & 255) as int;
        isProj = (p2 & 1) != 0; isLoad = (p2 & 2) != 0; isPush = (p2 & 4) != 0;
    }
    gfxReadMtx(gfxResolve(w1));
    if (isProj) {
        if (isLoad) { for (let i: int = 0; i < 16; i = i + 1) { GFX_P[i] = GFX_TM[i]; } }
        else {
            gfxMulTM(0, true);
            for (let j: int = 0; j < 16; j = j + 1) { GFX_P[j] = GFX_TR[j]; }
        }
    } else {
        if (isPush && GFX_MVN < 9) {
            for (let k: int = 0; k < 16; k = k + 1) { GFX_MV[(GFX_MVN + 1) * 16 + k] = GFX_MV[GFX_MVN * 16 + k]; }
            GFX_MVN = GFX_MVN + 1;
        }
        let b: int = GFX_MVN * 16;
        if (isLoad) { for (let m: int = 0; m < 16; m = m + 1) { GFX_MV[b + m] = GFX_TM[m]; } }
        else {
            gfxMulTM(b, false);
            for (let n: int = 0; n < 16; n = n + 1) { GFX_MV[b + n] = GFX_TR[n]; }
        }
    }
    GFX_MPDIRTY = true;
}

function gfxUpdateMP() => void {
    let b: int = GFX_MVN * 16;
    for (let r: int = 0; r < 4; r = r + 1) {
        for (let c: int = 0; c < 4; c = c + 1) {
            let s: double = 0.0;
            for (let k: int = 0; k < 4; k = k + 1) { s = s + GFX_MV[b + r * 4 + k] * GFX_P[k * 4 + c]; }
            GFX_MP[r * 4 + c] = s;
        }
    }
    GFX_MPDIRTY = false;
}

function gfxVtx(addr: i64, n: int, v0: int) => void {
    if (GFX_MPDIRTY) { gfxUpdateMP(); }
    let lit: bool = (GFX_GM & 131072) != 0;
    let b: int = GFX_MVN * 16;
    for (let i: int = 0; i < n; i = i + 1) {
        let vi: int = v0 + i;
        let o: int = (addr as int) + i * 16;
        if (vi < 64 && o >= 0 && o + 16 <= N64_RDRAM_SIZE) {
            let x: double = n64Sx16(n64Be16(N64_RDRAM, o)) as double;
            let y: double = n64Sx16(n64Be16(N64_RDRAM, o + 2)) as double;
            let z: double = n64Sx16(n64Be16(N64_RDRAM, o + 4)) as double;
            VB_X[vi] = x * GFX_MP[0] + y * GFX_MP[4] + z * GFX_MP[8] + GFX_MP[12];
            VB_Y[vi] = x * GFX_MP[1] + y * GFX_MP[5] + z * GFX_MP[9] + GFX_MP[13];
            VB_Z[vi] = x * GFX_MP[2] + y * GFX_MP[6] + z * GFX_MP[10] + GFX_MP[14];
            VB_W[vi] = x * GFX_MP[3] + y * GFX_MP[7] + z * GFX_MP[11] + GFX_MP[15];
            VB_S[vi] = (n64Sx16(n64Be16(N64_RDRAM, o + 8)) as double) / 32.0 * GFX_TSC;
            VB_T[vi] = (n64Sx16(n64Be16(N64_RDRAM, o + 10)) as double) / 32.0 * GFX_TTC;
            VB_A[vi] = N64_RDRAM[o + 15] as double;
            if (lit) {
                let nx: double = n64Sx8(N64_RDRAM[o + 12] as i64) as double;
                let ny: double = n64Sx8(N64_RDRAM[o + 13] as i64) as double;
                let nz: double = n64Sx8(N64_RDRAM[o + 14] as i64) as double;
                let tx: double = nx * GFX_MV[b] + ny * GFX_MV[b + 4] + nz * GFX_MV[b + 8];
                let ty: double = nx * GFX_MV[b + 1] + ny * GFX_MV[b + 5] + nz * GFX_MV[b + 9];
                let tz: double = nx * GFX_MV[b + 2] + ny * GFX_MV[b + 6] + nz * GFX_MV[b + 10];
                let len: double = cp1Sqrt(tx * tx + ty * ty + tz * tz);
                if (len > 0.0001) { tx = tx / len; ty = ty / len; tz = tz / len; }
                let r: double = GFX_LCOL[GFX_NLIGHT * 3] as double;
                let g: double = GFX_LCOL[GFX_NLIGHT * 3 + 1] as double;
                let bl: double = GFX_LCOL[GFX_NLIGHT * 3 + 2] as double;
                for (let l: int = 0; l < GFX_NLIGHT; l = l + 1) {
                    let d: double = (tx * (GFX_LDIR[l * 3] as double) + ty * (GFX_LDIR[l * 3 + 1] as double) + tz * (GFX_LDIR[l * 3 + 2] as double)) / 127.0;
                    if (d > 0.0) {
                        r = r + d * (GFX_LCOL[l * 3] as double);
                        g = g + d * (GFX_LCOL[l * 3 + 1] as double);
                        bl = bl + d * (GFX_LCOL[l * 3 + 2] as double);
                    }
                }
                VB_R[vi] = rdpClamp255(r); VB_G[vi] = rdpClamp255(g); VB_B[vi] = rdpClamp255(bl);
            } else {
                VB_R[vi] = N64_RDRAM[o + 12] as double;
                VB_G[vi] = N64_RDRAM[o + 13] as double;
                VB_B[vi] = N64_RDRAM[o + 14] as double;
            }
        }
    }
}

function gfxLoadCL(slot: int, vi: int) => void {
    let o: int = slot * 10;
    CL[o] = VB_X[vi]; CL[o + 1] = VB_Y[vi]; CL[o + 2] = VB_Z[vi]; CL[o + 3] = VB_W[vi];
    CL[o + 4] = VB_R[vi]; CL[o + 5] = VB_G[vi]; CL[o + 6] = VB_B[vi]; CL[o + 7] = VB_A[vi];
    CL[o + 8] = VB_S[vi]; CL[o + 9] = VB_T[vi];
}

// Sutherland-Hodgman against the near plane z + w >= 0
function gfxClipNear() => void {
    let cnt: int = 0;
    for (let i: int = 0; i < CL_N; i = i + 1) {
        let p: int = (i + CL_N - 1) % CL_N;
        let dc: double = CL[i * 10 + 2] + CL[i * 10 + 3];
        let dp: double = CL[p * 10 + 2] + CL[p * 10 + 3];
        if (dc >= 0.0) {
            if (dp < 0.0 && cnt < 7) {
                let tt: double = dp / (dp - dc);
                for (let k: int = 0; k < 10; k = k + 1) { CM[cnt * 10 + k] = CL[p * 10 + k] + (CL[i * 10 + k] - CL[p * 10 + k]) * tt; }
                cnt = cnt + 1;
            }
            if (cnt < 8) { for (let k2: int = 0; k2 < 10; k2 = k2 + 1) { CM[cnt * 10 + k2] = CL[i * 10 + k2]; } cnt = cnt + 1; }
        } else if (dp >= 0.0 && cnt < 8) {
            let t2: double = dp / (dp - dc);
            for (let k3: int = 0; k3 < 10; k3 = k3 + 1) { CM[cnt * 10 + k3] = CL[p * 10 + k3] + (CL[i * 10 + k3] - CL[p * 10 + k3]) * t2; }
            cnt = cnt + 1;
        }
    }
    for (let j: int = 0; j < cnt * 10; j = j + 1) { CL[j] = CM[j]; }
    CL_N = cnt;
}

// CL slots a, b, c -> cull, viewport, rasterize
function gfxEmit(a: int, b: int, c: int) => void {
    GFX_SL[0] = a; GFX_SL[1] = b; GFX_SL[2] = c;
    for (let i: int = 0; i < 3; i = i + 1) {
        let o: int = GFX_SL[i] * 10;
        let w: double = CL[o + 3];
        if (w < 0.00001) { w = 0.00001; }
        let iw: double = 1.0 / w;
        let nx: double = CL[o] * iw;
        let ny: double = CL[o + 1] * iw;
        let nz: double = CL[o + 2] * iw;
        TR_X[i] = nx * GFX_VPS[0] + GFX_VPT[0];
        TR_Y[i] = ny * GFX_VPS[1] + GFX_VPT[1];
        TR_Z[i] = (nz * GFX_VPS[2] + GFX_VPT[2]) * 64.0;
        TR_IW[i] = iw;
        TR_R[i] = CL[o + 4]; TR_G[i] = CL[o + 5]; TR_B[i] = CL[o + 6]; TR_A[i] = CL[o + 7];
        TR_S[i] = CL[o + 8] * iw; TR_T[i] = CL[o + 9] * iw;
    }
    // face direction from the screen space area (screen y points down: negative area = counter clockwise on screen = front)
    let area: double = (TR_X[1] - TR_X[0]) * (TR_Y[2] - TR_Y[0]) - (TR_X[2] - TR_X[0]) * (TR_Y[1] - TR_Y[0]);
    if (area == 0.0) { return; }
    let front: bool = false;
    if (GFX_VPS[1] < 0.0) { front = area < 0.0; } else { front = area > 0.0; }
    let cullF: i64 = 512;
    let cullB: i64 = 1024;
    if (GFX_UC != 3) { cullF = 4096; cullB = 8192; }
    if ((GFX_GM & cullB) != 0 && !front) { return; }
    if ((GFX_GM & cullF) != 0 && front) { return; }
    RDP_TRI_TILE = GFX_TILE;
    rdpTriangle();
}

function gfxTri(a: int, b: int, c: int) => void {
    if (a >= 64 || b >= 64 || c >= 64 || a < 0 || b < 0 || c < 0) { return; }
    GFX_VI[0] = a; GFX_VI[1] = b; GFX_VI[2] = c;
    let andc: int = 255;
    let needClip: bool = false;
    for (let i: int = 0; i < 3; i = i + 1) {
        let x: double = VB_X[GFX_VI[i]]; let y: double = VB_Y[GFX_VI[i]]; let z: double = VB_Z[GFX_VI[i]]; let w: double = VB_W[GFX_VI[i]];
        let code: int = 0;
        if (x < 0.0 - w) { code = code | 1; }
        if (x > w) { code = code | 2; }
        if (y < 0.0 - w) { code = code | 4; }
        if (y > w) { code = code | 8; }
        if (z < 0.0 - w) { code = code | 16; }
        if (z > w) { code = code | 32; }
        andc = andc & code;
        if ((code & 16) != 0 || w < 0.0001) { needClip = true; }
    }
    if (andc != 0) { return; }                          // completely outside one plane
    for (let s: int = 0; s < 3; s = s + 1) { gfxLoadCL(s, GFX_VI[s]); }
    CL_N = 3;
    if (needClip) { gfxClipNear(); }
    for (let j: int = 1; j + 1 < CL_N; j = j + 1) { gfxEmit(0, j, j + 1); }
}

function gfxViewport(a: i64) => void {
    let o: int = a as int;
    if (o < 0 || o + 16 > N64_RDRAM_SIZE) { return; }
    GFX_VPS[0] = (n64Sx16(n64Be16(N64_RDRAM, o)) as double) / 4.0;
    GFX_VPS[1] = 0.0 - ((n64Sx16(n64Be16(N64_RDRAM, o + 2)) as double) / 4.0);      // microcode negates vscale.y: screenY = vtrans.y - ndcY * vscale.y
    GFX_VPS[2] = n64Sx16(n64Be16(N64_RDRAM, o + 4)) as double;
    GFX_VPT[0] = (n64Sx16(n64Be16(N64_RDRAM, o + 8)) as double) / 4.0;
    GFX_VPT[1] = (n64Sx16(n64Be16(N64_RDRAM, o + 10)) as double) / 4.0;
    GFX_VPT[2] = n64Sx16(n64Be16(N64_RDRAM, o + 12)) as double;
}

function gfxLight(slot: int, a: i64) => void {
    let o: int = a as int;
    if (slot < 0 || slot > 9 || o < 0 || o + 16 > N64_RDRAM_SIZE) { return; }
    GFX_LCOL[slot * 3] = N64_RDRAM[o] as int;
    GFX_LCOL[slot * 3 + 1] = N64_RDRAM[o + 1] as int;
    GFX_LCOL[slot * 3 + 2] = N64_RDRAM[o + 2] as int;
    GFX_LDIR[slot * 3] = n64Sx8(N64_RDRAM[o + 8] as i64) as int;
    GFX_LDIR[slot * 3 + 1] = n64Sx8(N64_RDRAM[o + 9] as i64) as int;
    GFX_LDIR[slot * 3 + 2] = n64Sx8(N64_RDRAM[o + 10] as i64) as int;
}

function gfxSetOther(high: bool, shift: int, len: int, w1: i64) => void {
    let mask: i64 = ((1 << len) - 1) << shift;
    if (high) { GFX_OMH = (GFX_OMH & (~mask)) | (w1 & mask); }
    else { GFX_OML = (GFX_OML & (~mask)) | (w1 & mask); }
    rdpCommand((239 << 24) | (GFX_OMH & 16777215), GFX_OML & N64_M32);
}

function gfxOtherCmd(high: bool, w0: i64, w1: i64) => void {
    let sh: int = ((w0 >> 8) & 255) as int;
    let ln: int = (w0 & 255) as int;
    if (GFX_UC == 3) {
        ln = ln + 1;
        sh = 32 - sh - ln;
    }
    if (ln > 0 && ln <= 32 && sh >= 0) { gfxSetOther(high, sh, ln, w1); }
}

function gfxMoveWord(index: int, offset: int, w1: i64) => void {
    if (index == 6) {                                    // G_MW_SEGMENT
        GFX_SEG[(offset >> 2) & 15] = w1 & 536870911;
    } else if (index == 2) {                             // G_MW_NUMLIGHT
        if (GFX_UC == 1) { GFX_NLIGHT = (((w1 & 65535) as int) / 32) - 1; }
        else { GFX_NLIGHT = ((w1 & 65535) as int) / 24; }
        if (GFX_NLIGHT < 0) { GFX_NLIGHT = 0; }
        if (GFX_NLIGHT > 7) { GFX_NLIGHT = 7; }
    }
    // fog (8), clip ratio, perspective norm, matrix words: not needed yet
}

function gfxMoveMem(w0: i64, w1: i64) => void {
    let a: i64 = gfxResolve(w1);
    if (GFX_UC == 3) {
        let idx: int = (w0 & 255) as int;
        let off: int = (((w0 >> 8) & 255) as int) * 8;
        if (idx == 8) { gfxViewport(a); }
        else if (idx == 10) { gfxLight((off / 24) - 2, a); }
    } else {
        let idx2: int = ((w0 >> 16) & 255) as int;
        if (idx2 == 128) { gfxViewport(a); }
        else if (idx2 >= 134 && idx2 <= 156) { gfxLight((idx2 - 134) / 2, a); }
    }
}

function gfxTriIdx(a: int, b: int, c: int, div: int) => void { gfxTri(a / div, b / div, c / div); }

function gfxGeometry(op: int, w0: i64, w1: i64) => void {
    let c1: int = ((w0 >> 16) & 255) as int;
    let c2: int = ((w0 >> 8) & 255) as int;
    let c3: int = (w0 & 255) as int;
    let d1: int = ((w1 >> 16) & 255) as int;
    let d2: int = ((w1 >> 8) & 255) as int;
    let d3: int = (w1 & 255) as int;
    let handled: bool = false;
    if (GFX_UC == 3) {
        handled = true;
        if (op == 1) { let n: int = ((w0 >> 12) & 255) as int; let v0: int = (((w0 >> 1) & 127) as int) - n; gfxVtx(gfxResolve(w1), n, v0); }
        else if (op == 5) { gfxTriIdx(c1, c2, c3, 2); }
        else if (op == 6 || op == 7) { gfxTriIdx(c1, c2, c3, 2); gfxTriIdx(d1, d2, d3, 2); }
        else if (op == 218) { gfxMtx(w0, w1); }
        else if (op == 216) {                                          // G_POPMTX
            let num: int = ((w1 as int) / 64);
            GFX_MVN = GFX_MVN - num;
            if (GFX_MVN < 0) { GFX_MVN = 0; }
            GFX_MPDIRTY = true;
        }
        else if (op == 217) { GFX_GM = (GFX_GM & (w0 & 16777215)) | (w1 & N64_M32); }
        else if (op == 219) { gfxMoveWord(((w0 >> 16) & 255) as int, (w0 & 65535) as int, w1); }
        else if (op == 220) { gfxMoveMem(w0, w1); }
        else if (op == 215) { GFX_TSC = (((w1 >> 16) & 65535) as double) / 65536.0; GFX_TTC = ((w1 & 65535) as double) / 65536.0; GFX_TILE = ((w0 >> 8) & 7) as int; }
        else if (op == 226) { gfxOtherCmd(false, w0, w1); }
        else if (op == 227) { gfxOtherCmd(true, w0, w1); }
        else if (op == 3 || op == 4 || op == 0 || op == 225 || op == 224 || op == 221) { }      // CULLDL, BRANCH_Z, NOOP, RDPHALF_1, SPNOOP, LOAD_UCODE: ignored
        else { handled = false; }
    } else {
        handled = true;
        if (op == 4) {                                                  // G_VTX
            if (GFX_UC == 1) { gfxVtx(gfxResolve(w1), (((w0 >> 20) & 15) as int) + 1, ((w0 >> 16) & 15) as int); }
            else { gfxVtx(gfxResolve(w1), (((w0 >> 10) & 63) as int) + 1, c1 / 2); }
        }
        else if (op == 191) { if (GFX_UC == 1) { gfxTriIdx(d1, d2, d3, 10); } else { gfxTriIdx(d1, d2, d3, 2); } }      // G_TRI1
        else if (op == 177 && GFX_UC == 2) { gfxTriIdx(c1, c2, c3, 2); gfxTriIdx(d1, d2, d3, 2); }                       // F3DEX G_TRI2
        else if (op == 176 && GFX_UC == 2) { let q0: int = ((w1 >> 24) & 255) as int; gfxTriIdx(q0, d1, d2, 2); gfxTriIdx(q0, d2, d3, 2); }
        else if (op == 1) { gfxMtx(w0, w1); }
        else if (op == 189) { if (GFX_MVN > 0) { GFX_MVN = GFX_MVN - 1; GFX_MPDIRTY = true; } }                          // F3D G_POPMTX
        else if (op == 182) { GFX_GM = GFX_GM & (~(w1 & N64_M32)); }                                                      // CLEARGEOMETRYMODE
        else if (op == 183) { GFX_GM = GFX_GM | (w1 & N64_M32); }                                                         // SETGEOMETRYMODE
        else if (op == 188) { gfxMoveWord((w0 & 255) as int, ((w0 >> 8) & 65535) as int, w1); }                           // MOVEWORD
        else if (op == 3) { gfxMoveMem(w0, w1); }
        else if (op == 187) { GFX_TSC = (((w1 >> 16) & 65535) as double) / 65536.0; GFX_TTC = ((w1 & 65535) as double) / 65536.0; GFX_TILE = ((w0 >> 8) & 7) as int; }
        else if (op == 185) { gfxOtherCmd(false, w0, w1); }
        else if (op == 186) { gfxOtherCmd(true, w0, w1); }
        else if (op == 0 || op == 178 || op == 179 || op == 180 || op == 181 || op == 175) { }                          // NOOP, RDPHALFs, CULLDL, BRANCH_Z: ignored
        else { handled = false; }
    }
    if (!handled) {
        let t: Str.String;
        t.append("gfx geometry command ");
        n64Hex(&t, op as i64, 2);
        t.append(" w0=");
        n64Hex(&t, w0, 8);
        t.append(" w1=");
        n64Hex(&t, w1, 8);
        t.append(" ucode ");
        t.appendInt(GFX_UC);
        t.append(" ignored (n64/n64_gfx_hle.os gfxGeometry)");
        n64Note(4, t.cstr());
    }
}

// dl = physical address of the display list. Runs until the outermost G_ENDDL.
function gfxRun(dl: i64) => void {
    if (!GFX_INIT) { gfxInit(); }
    GFX_SP = 0;
    GFX_MVN = 0;
    GFX_MPDIRTY = true;
    let pc: i64 = dl & 536870911;
    let budget: int = 2000000;                // safety stop against a runaway list
    let go: bool = true;
    while (go && !N64_HALT) {
        budget = budget - 1;
        if (budget <= 0) { n64Todo("display list ran for 2,000,000 commands without ENDDL (gfxRun)"); go = false; }
        let o: int = pc as int;
        if (o < 0 || o + 8 > N64_RDRAM_SIZE) { n64TodoHex("display list pointer outside RDRAM:", pc); go = false; }
        if (go) {
            let w0: i64 = n64Be32(N64_RDRAM, o);
            let w1: i64 = n64Be32(N64_RDRAM, o + 4);
            let op: int = ((w0 >> 24) & 255) as int;
            pc = pc + 8;
            if (op == 228 || op == 229) {                                 // TEXTURE_RECTANGLE (+FLIP): two RDPHALF words follow (s,t then dsdx,dtdy)
                if (o + 24 <= N64_RDRAM_SIZE) {
                    let st: i64 = n64Be32(N64_RDRAM, o + 12);
                    let dd: i64 = n64Be32(N64_RDRAM, o + 20);
                    rdpTexRect(w0, w1, st, dd, op == 229);
                }
                pc = pc + 16;
            } else if (op >= 228) {                                       // 0xE6..0xFF: RDP commands, any ucode
                if (op == 239) { GFX_OMH = w0 & 16777215; GFX_OML = w1 & N64_M32; }
                if (op >= 253) { w1 = gfxResolve(w1); }                   // SETTIMG / SETZIMG / SETCIMG carry segmented addresses
                rdpCommand(w0, w1);
            } else if ((GFX_UC == 3 && op == 222) || (GFX_UC != 3 && op == 6)) {          // G_DL
                let target: i64 = gfxResolve(w1);
                if (((w0 >> 16) & 255) == 0) {                            // call: remember where to return
                    if (GFX_SP < 18) { GFX_STACK[GFX_SP] = pc; GFX_SP = GFX_SP + 1; }
                }
                pc = target;                                             // flag 1 = branch (no return)
            } else if ((GFX_UC == 3 && op == 223) || (GFX_UC != 3 && op == 184)) {        // G_ENDDL
                if (GFX_SP == 0) { go = false; }
                else { GFX_SP = GFX_SP - 1; pc = GFX_STACK[GFX_SP]; }
            } else if (op == 0 && GFX_UC == 3) {
                // G_NOOP
            } else {
                gfxGeometry(op, w0, w1);
            }
        }
    }
}
