// gfx.os - backbuffer drawing. All drawing goes to a RAM backbuffer (width*height u32, pitch = width);
// gfxPresent() copies it to the GOP framebuffer. The mouse cursor is drawn straight onto the framebuffer
// (gfxDrawCursor) so moving it never forces a recompose.
// HOW TO EXPAND: dirty rectangles (track a union rect, present only that), alpha blend, gradients,
//   rounded corners, icons (small u32 arrays + gfxBlit).

let GF_FB: u64 = 0;
let GF_BB: u64 = 0;
let GF_W: int = 0;
let GF_H: int = 0;
let GF_PITCH: int = 0;
let CLIP_X0: int = 0;
let CLIP_Y0: int = 0;
let CLIP_X1: int = 0;
let CLIP_Y1: int = 0;
let CUR_ROWS: u32[12];

function gfxInit(fbBase: u64, w: int, h: int, pitch: int, bb: u64) => void {
    GF_FB = fbBase;
    GF_BB = bb;
    GF_W = w;
    GF_H = h;
    GF_PITCH = pitch;
    CLIP_X0 = 0;
    CLIP_Y0 = 0;
    CLIP_X1 = w;
    CLIP_Y1 = h;
    // 12x12 arrow, bit 11 = leftmost pixel
    CUR_ROWS[0] = 0x800 as u32;
    CUR_ROWS[1] = 0xC00 as u32;
    CUR_ROWS[2] = 0xE00 as u32;
    CUR_ROWS[3] = 0xF00 as u32;
    CUR_ROWS[4] = 0xF80 as u32;
    CUR_ROWS[5] = 0xFC0 as u32;
    CUR_ROWS[6] = 0xFE0 as u32;
    CUR_ROWS[7] = 0xFF0 as u32;
    CUR_ROWS[8] = 0xF80 as u32;
    CUR_ROWS[9] = 0xD80 as u32;
    CUR_ROWS[10] = 0x8C0 as u32;
    CUR_ROWS[11] = 0x0C0 as u32;
}

function gfxClipReset() => void {
    CLIP_X0 = 0;
    CLIP_Y0 = 0;
    CLIP_X1 = GF_W;
    CLIP_Y1 = GF_H;
}

// Clip rect = given rect intersected with the screen.
function gfxClipSet(x: int, y: int, w: int, h: int) => void {
    let x1: int = x + w;
    let y1: int = y + h;
    if (x < 0) { CLIP_X0 = 0; } else { CLIP_X0 = x; }
    if (y < 0) { CLIP_Y0 = 0; } else { CLIP_Y0 = y; }
    if (x1 > GF_W) { CLIP_X1 = GF_W; } else { CLIP_X1 = x1; }
    if (y1 > GF_H) { CLIP_Y1 = GF_H; } else { CLIP_Y1 = y1; }
}

function fillRect(x0: int, y0: int, w: int, h: int, c: int) => void {
    let xa: int = x0;
    let ya: int = y0;
    let xb: int = x0 + w;
    let yb: int = y0 + h;
    if (xa < CLIP_X0) { xa = CLIP_X0; }
    if (ya < CLIP_Y0) { ya = CLIP_Y0; }
    if (xb > CLIP_X1) { xb = CLIP_X1; }
    if (yb > CLIP_Y1) { yb = CLIP_Y1; }
    if (xa >= xb || ya >= yb) {
        return;
    }
    let bb: u32* = GF_BB as u32*;
    let col: u32 = c as u32;
    let y: int = ya;
    while (y < yb) {
        let row: int = y * GF_W;
        let x: int = xa;
        while (x < xb) {
            bb[row + x] = col;
            x = x + 1;
        }
        y = y + 1;
    }
}

function strokeRect(x: int, y: int, w: int, h: int, c: int) => void {
    fillRect(x, y, w, 1, c);
    fillRect(x, y + h - 1, w, 1, c);
    fillRect(x, y, 1, h, c);
    fillRect(x + w - 1, y, 1, h, c);
}

// Draw a sw x sh image of u32 pixels (0x00RRGGBB), each pixel scaled to scale x scale. Emulators use this.
function gfxBlit(src: u32*, sw: int, sh: int, dx: int, dy: int, scale: int) => void {
    let y: int = 0;
    while (y < sh) {
        let x: int = 0;
        while (x < sw) {
            fillRect(dx + x * scale, dy + y * scale, scale, scale, src[y * sw + x] as int);
            x = x + 1;
        }
        y = y + 1;
    }
}

// Copy a backbuffer rectangle to the framebuffer (clamped to the screen).
function gfxPresentRect(x0: int, y0: int, w: int, h: int) => void {
    let xa: int = x0;
    let ya: int = y0;
    let xb: int = x0 + w;
    let yb: int = y0 + h;
    if (xa < 0) { xa = 0; }
    if (ya < 0) { ya = 0; }
    if (xb > GF_W) { xb = GF_W; }
    if (yb > GF_H) { yb = GF_H; }
    if (xa >= xb || ya >= yb) {
        return;
    }
    let bb: u32* = GF_BB as u32*;
    let fb: u32* = GF_FB as u32*;
    let y: int = ya;
    while (y < yb) {
        let src: int = y * GF_W;
        let dst: int = y * GF_PITCH;
        let x: int = xa;
        while (x < xb) {
            fb[dst + x] = bb[src + x];
            x = x + 1;
        }
        y = y + 1;
    }
}

function gfxPresent() => void {
    gfxPresentRect(0, 0, GF_W, GF_H);
}

// Arrow cursor drawn directly on the framebuffer: black shadow (+1,+1) then white body.
function gfxDrawCursor(x: int, y: int) => void {
    let fb: u32* = GF_FB as u32*;
    let layer: int = 0;
    while (layer < 2) {
        let off: int = 1 - layer;
        let col: u32 = 0x00FFFFFF as u32;
        if (layer == 0) { col = 0x00101010 as u32; }
        let r: int = 0;
        while (r < 12) {
            let bits: u32 = CUR_ROWS[r];
            let c: int = 0;
            while (c < 12) {
                let sh: u32 = (11 - c) as u32;
                if (((bits >> sh) & 1) != 0) {
                    let px: int = x + c + off;
                    let py: int = y + r + off;
                    if (px >= 0 && px < GF_W && py >= 0 && py < GF_H) {
                        fb[py * GF_PITCH + px] = col;
                    }
                }
                c = c + 1;
            }
            r = r + 1;
        }
        layer = layer + 1;
    }
}
