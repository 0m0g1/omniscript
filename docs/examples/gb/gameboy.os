// docs/examples/gb/gameboy.os
// Game Boy, Game Boy Color and Game Boy Advance emulator application. The core is picked by file extension:
// ".gba" uses gba.os, anything else uses gb.os.
//
// Run:    .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gameboy.os
//         (set ROM_PATH below, pass a ROM as an argument, or type a path in the window and press Enter)
// Build:  .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gameboy.os --make -o gameboy.exe
//         then drop a .gb / .gba file onto gameboy.exe, or run: gameboy.exe game.gba
//
// Keys:   Arrows = d-pad, Z = A, X = B, Enter = Start, Backspace = Select, A = L, S = R (GBA)
//         P pause, R reset, Tab (hold) fast-forward, C colour palette (GB), M mute, Esc quit
// Saves:  GB battery-backed games keep their save RAM in "<rom path>.sav" next to the ROM
//         (MBC3 games with a clock also store the clock and catch up on the real time that passed).
//         GBA games use 128K flash, kept in "<rom path>.sav" the same way.
// Sound:  44.1 kHz stereo through OpenAL (gbsound_al.os). GB: four-channel APU. GBA: Direct Sound only.
// Carts:  GB / GBC: no mapper, MBC1, MBC2, MBC3 (+clock), MBC5, up to 2 MB (GBC mode when header 0x143 bit 7 is set). GBA: up to 32 MB.
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module Str = import "standard/1/String.os";
module Time = import "standard/1/Time.os";
module C = import "standard/1/Canvas.os";
module GB = import "gb.os";
module GBA = import "gba.os";
module UI = import "standard/1/Ui.os";
module SND = import "gbsound_al.os";

// ---- settings ----
// used when no argument is given; "" = none
// let ROM_PATH: char* = r"docs\examples\gb\roms\tobutobugirl\tobutobugirl\tobu.gb";
let ROM_PATH: char* = r"docs\examples\gb\roms\Legend of Zelda, The - Oracle of Ages (USA, Australia).gbc";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon - Gold Version (USA, Europe) (SGB Enhanced) (GB Compatible).gbc";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon Trading Card Game (USA, Australia) (SGB Enhanced) (GB Compatible).gbc";
// let ROM_PATH: char* = r"docs\examples\gb\roms\pakupakugb.gb";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Grand Theft Auto Advance\Grand Theft Auto Advance (USA).gba";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Summon Night_ Swordcraft Story\Summon Night - Swordcraft Story (USA).gba";
// let ROM_PATH: char* = r"docs\examples\gb\roms\Legend of Zelda, The_ The Minish Cap\Legend of Zelda, The - The Minish Cap (USA).gba";
let SCALE: int = 3;
let BAR_H: int = 52;          // toolbar height in pixels

let RBUF: u8[2097152];
let SAVEBUF: u8[131072];
let RTCB: u8[16];
let PIX: u8[92160];
let PAL: u8[48];
let FFB: i16[8192];           // fast-forward audio: every 6th stereo sample of the frames run in one tick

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

// True when the path ends in ".gba" (any letter case).
function isGbaPath(path: char*) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let r: bool = false;
    if (n >= 4) {
        let c0: int = path[n - 4];
        let c1: int = path[n - 3];
        let c2: int = path[n - 2];
        let c3: int = path[n - 1];
        // '.' = 46, 'g' = 103, 'b' = 98, 'a' = 97; "| 32" lowercases letters
        r = (c0 == 46 && (c1 | 32) == 103 && (c2 | 32) == 98 && (c3 | 32) == 97);
    }
    return r;
}

// Reads a GB file into RBUF. Returns the byte count, or -1 on failure.
function loadFile(path: char*) => int {
    let f: IO.File;
    let n: int = -1;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 2097152) {
            let got: u64 = f.readBytes(RBUF as void*, sz as u64);
            n = got as int;
        }
        f.close();
    }
    return n;
}

// Reads a GBA file straight into the core's ROM buffer. Returns the byte count, or -1 on failure.
function loadGbaFile(adv: GBA.GameBoyAdvance*, path: char*) => int {
    let f: IO.File;
    let n: int = -1;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 0 && sz <= 33554432) {
            let got: u64 = f.readBytes(adv.romPtr() as void*, sz as u64);
            n = got as int;
        }
        f.close();
    }
    return n;
}

// Loads the .sav file (if any) into cart RAM and the MBC3 clock, and remembers it as the last saved state.
function loadSave(gb: GB.GameBoy*, path: char*) => void {
    let n: int = gb.ramBytes;
    for (let i: int = 0; i < 131072; i = i + 1) { SAVEBUF[i] = 0 as u8; }
    if (gb.battery && (n > 0 || gb.rtc)) {
        let f: IO.File;
        if (f.open(path, IO.MODE_READ)) {
            let sz: i64 = f.size();
            let want: i64 = n as i64;
            if (sz < want) { want = sz; }
            if (want > 0) { f.readBytes(gb.ramPtr() as void*, want as u64); }
            if (gb.rtc && sz >= ((n + 16) as i64)) {
                f.readBytes(RTCB as void*, 16 as u64);
                let now: int = Time.unixSeconds() as int;
                gb.rtcImport(RTCB, now);
            }
            f.close();
        }
        let p: u8* = gb.ramPtr();
        for (let i: int = 0; i < n; i = i + 1) { SAVEBUF[i] = p[i]; }
    }
}

// Writes the .sav file if cart RAM (or the clock) changed since the last write. force also writes the
// clock of MBC3 games, so a closed game picks up the right time next start.
function syncSave(gb: GB.GameBoy*, path: char*, force: bool) => void {
    let n: int = gb.ramBytes;
    if (gb.battery && (n > 0 || gb.rtc)) {
        let p: u8* = gb.ramPtr();
        let diff: bool = false;
        if (force && gb.rtc) { diff = true; }
        if (gb.rtcDirty) { diff = true; }
        for (let i: int = 0; i < n; i = i + 1) {
            if (p[i] != SAVEBUF[i]) { diff = true; }
        }
        if (diff) {
            let f: IO.File;
            if (f.open(path, IO.MODE_WRITE)) {
                if (n > 0) { f.writeBytes(p as void*, n as u64); }
                if (gb.rtc) {
                    let now: int = Time.unixSeconds() as int;
                    gb.rtcExport(RTCB, now);
                    f.writeBytes(RTCB as void*, 16 as u64);
                }
                f.close();
                for (let i: int = 0; i < n; i = i + 1) { SAVEBUF[i] = p[i]; }
                gb.rtcDirty = false;
            }
        }
    }
}

// Loads a GBA .sav file into the core's flash, if there is one.
function loadGbaSave(adv: GBA.GameBoyAdvance*, path: char*) => void {
    let f: IO.File;
    if (f.open(path, IO.MODE_READ)) {
        let sz: i64 = f.size();
        if (sz > 131072) { sz = 131072; }
        if (sz > 0) { f.readBytes(adv.savePtr() as void*, sz as u64); }
        f.close();
    }
}

// Writes the GBA flash to disk if the game changed it.
function syncGbaSave(adv: GBA.GameBoyAdvance*, path: char*) => void {
    if (adv.saveDirty) {
        let f: IO.File;
        if (f.open(path, IO.MODE_WRITE)) {
            f.writeBytes(adv.savePtr() as void*, 131072 as u64);
            f.close();
            adv.saveDirty = false;
        }
    }
}

// Appends every step-th stereo frame of p[0..na) to FFB (after n frames already there). Returns the new count.
function decimate(p: i16*, na: int, step: int, n: int) => int {
    let cnt: int = n;
    for (let j: int = 0; j < na; j = j + step) {
        if (cnt < 4000) {
            FFB[cnt * 2] = p[j * 2];
            FFB[cnt * 2 + 1] = p[j * 2 + 1];
            cnt = cnt + 1;
        }
    }
    return cnt;
}

// GLFW key code for GB joypad index 0 Right, 1 Left, 2 Up, 3 Down, 4 A, 5 B, 6 Select, 7 Start.
function keyCode(idx: int) => int {
    let k: int = 0;
    if (idx == 0) { k = 262; }
    if (idx == 1) { k = 263; }
    if (idx == 2) { k = 265; }
    if (idx == 3) { k = 264; }
    if (idx == 4) { k = 90; }
    if (idx == 5) { k = 88; }
    if (idx == 6) { k = 259; }
    if (idx == 7) { k = 257; }
    return k;
}

// GLFW key code for GBA index 0 A, 1 B, 2 Select, 3 Start, 4 Right, 5 Left, 6 Up, 7 Down, 8 R, 9 L.
function gbaKeyCode(idx: int) => int {
    let k: int = 0;
    if (idx == 0) { k = 90; }
    if (idx == 1) { k = 88; }
    if (idx == 2) { k = 259; }
    if (idx == 3) { k = 257; }
    if (idx == 4) { k = 262; }
    if (idx == 5) { k = 263; }
    if (idx == 6) { k = 265; }
    if (idx == 7) { k = 264; }
    if (idx == 8) { k = 83; }
    if (idx == 9) { k = 65; }
    return k;
}

// Loads a ROM into the matching core. Returns 0 = failed, 1 = GB, 2 = GBA. Sets savePath.
function loadGame(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, path: char*, savePath: Str.String*) => int {
    let kind: int = 0;
    savePath.set(path);
    savePath.append(".sav");
    if (isGbaPath(path)) {
        let n: int = loadGbaFile(adv, path);
        if (n > 0) {
            if (adv.romReady(n)) {
                loadGbaSave(adv, savePath.cstr());
                kind = 2;
            }
        }
    } else {
        let n: int = loadFile(path);
        if (n > 0) {
            if (gb.loadRom(RBUF, n)) {
                // don't carry the previous game's cart RAM over
                let p: u8* = gb.ramPtr();
                for (let i: int = 0; i < gb.ramBytes; i = i + 1) { p[i] = 0 as u8; }
                loadSave(gb, savePath.cstr());
                kind = 1;
            }
        }
    }
    return kind;
}

function flushSave(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, kind: int, path: char*, force: bool) => void {
    if (kind == 1) { syncSave(gb, path, force); }
    if (kind == 2) { syncGbaSave(adv, path); }
}

function main(argc: int, argv: char**) => int {
    initPalettes();
    let startPath: char* = ROM_PATH;
    if (argc > 1) { startPath = argv[1]; }

    let gb: GB.GameBoy;
    let adv: GBA.GameBoyAdvance;
    let savePath: Str.String;
    let pending: Str.String;       // ROM to load on the next frame, empty = none
    pending.set(startPath);

    let app: C.Canvas;
    if (!app.init()) { return 2; }
    let win: C.Win* = app.createWindow("Game Boy", 240 * SCALE, 160 * SCALE + BAR_H);
    if (win == nullptr) {
        app.quit();
        return 3;
    }

    let ui: UI.Ui;
    ui.init(win);
    let root: UI.Node* = ui.root();
    root.style("background-color: #111118;");
    let bar: UI.Node* = root.row();
    bar.gap = 6.0;
    bar.padding = 8.0;
    let pathIn: UI.Node* = bar.input();
    pathIn.grow = 1.0;
    pathIn.setValue(startPath);
    let openB: UI.Node* = bar.button("Open");
    let pauseB: UI.Node* = bar.button("Pause");
    let resetB: UI.Node* = bar.button("Reset");
    let muteB: UI.Node* = bar.button("Mute");
    let fastB: UI.Node* = bar.button("Fast");
    let palB: UI.Node* = bar.button("Colour");

    let snd: SND.PcmOut;
    let sndOk: bool = snd.open(44100);
    let kind: int = 0;             // 0 none, 1 GB, 2 GBA
    let mute: bool = false;
    let paused: bool = false;
    let fastOn: bool = false;
    let pal: int = 0;
    let prevKeys: int = 0;
    let img: u32 = 0;
    let acc: double = 0.0;
    let rtcAcc: double = 0.0;
    let saveAcc: double = 0.0;
    let status: char* = "Type a .gb or .gba path above and press Enter.";
    let last: u64 = Time.monotonicNs();
    let frameS: double = 0.0167427;          // same frame time on both machines

    while (app.frame()) {
        if (win.isOpen) {
            ui.frame();
            let pen: C.Pen2D* = win.context2d();

            let now: u64 = Time.monotonicNs();
            let dt: double = ((now - last) as double) / 1000000000.0;
            last = now;
            if (dt > 0.1) { dt = 0.1; }

            if (win.keyPressed(256)) { win.close(); }
            let typing: bool = pathIn.focus;

            if (openB.pressed || pathIn.submitted) { pending.set(pathIn.getValue()); }

            if (pending.len > 0) {
                flushSave(&gb, &adv, kind, savePath.cstr(), true);
                kind = loadGame(&gb, &adv, pending.cstr(), &savePath);
                pending.clear();
                gb.audioClear();
                adv.audioClear();
                prevKeys = 0;
                paused = false;
                pauseB.setText("Pause");
                acc = 0.0;
                if (img != 0) { pen.freeImage(img); img = 0; }
                if (kind == 0) {
                    status = "Could not load that ROM.";
                    win.setTitle("Game Boy");
                } else if (kind == 1) {
                    win.setTitle("Game Boy");
                } else {
                    win.setTitle("Game Boy Advance");
                }
            }

            if (kind != 0) {
                if (pauseB.pressed || (!typing && win.keyPressed(80))) {
                    paused = !paused;
                    if (paused) { pauseB.setText("Resume"); } else { pauseB.setText("Pause"); }
                }
                if (resetB.pressed || (!typing && win.keyPressed(82))) {
                    if (kind == 2) {
                        adv.reset();
                    } else {
                        syncSave(&gb, savePath.cstr(), false);
                        gb.reset();
                        if (gb.battery && gb.ramBytes > 0) {
                            let rp: u8* = gb.ramPtr();
                            for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp[i] = SAVEBUF[i]; }
                        }
                    }
                    prevKeys = 0;
                }
            }
            if (muteB.pressed || (!typing && win.keyPressed(77))) {
                mute = !mute;
                if (mute) { muteB.setText("Unmute"); } else { muteB.setText("Mute"); }
            }
            if (fastB.pressed) {
                fastOn = !fastOn;
                if (fastOn) { fastB.setText("Normal"); } else { fastB.setText("Fast"); }
            }
            if (palB.pressed || (!typing && win.keyPressed(67))) { pal = (pal + 1) % 4; }

            // picture size: largest fit under the toolbar
            let scrW: int = 160;
            let scrH: int = 144;
            if (kind == 2) { scrW = 240; scrH = 160; }
            let areaW: float = win.width() as float;
            let areaH: float = (win.height() - BAR_H) as float;
            let sc: float = areaW / (scrW as float);
            let scY: float = areaH / (scrH as float);
            if (scY < sc) { sc = scY; }
            let w: float = (scrW as float) * sc;
            let h: float = (scrH as float) * sc;
            let ox: float = (areaW - w) / 2.0;
            let oy: float = (BAR_H as float) + (areaH - h) / 2.0;

            if (kind != 0) {
                if (kind == 2 && !typing && win.keyPressed(68)) { adv.dumpOam(); }
                if (kind == 2 && !typing && win.keyPressed(75)) { adv.dumpState(); }
                if (kind == 2 && !typing && win.keyPressed(73)) { Console.print("last missing swi: "); Console.print(adv.lastSwi); Console.print("  missed calls: "); Console.println(adv.swiMiss); }
                let nkeys: int = 8;
                if (kind == 2) { nkeys = 10; }
                let cur: int = 0;
                if (!typing) {
                    for (let i: int = 0; i < nkeys; i = i + 1) {
                        let code: int = keyCode(i);
                        if (kind == 2) { code = gbaKeyCode(i); }
                        if (win.keyDown(code)) { cur = cur | (1 << i); }
                    }
                }
                for (let i: int = 0; i < nkeys; i = i + 1) {
                    let m: int = 1 << i;
                    if ((cur & m) != (prevKeys & m)) {
                        if (kind == 2) {
                            adv.setKey(i, (cur & m) != 0);
                        } else {
                            gb.setKey(i, (cur & m) != 0);
                        }
                    }
                }
                prevKeys = cur;

                let fast: bool = fastOn || (!typing && win.keyDown(258));
                let todo: int = 0;
                if (paused) {
                    acc = 0.0;
                } else if (fast) {
                    todo = 6;
                    acc = 0.0;
                } else {
                    acc = acc + dt;
                    if (acc > 0.1) { acc = 0.1; }
                    while (acc >= frameS && todo < 4) {
                        acc = acc - frameS;
                        todo = todo + 1;
                    }
                }
                let ffN: int = 0;
                for (let k: int = 0; k < todo; k = k + 1) {
                    if (kind == 2) {
                        adv.runFrame(280896);          // 228 lines of 1232 clocks
                    } else {
                        gb.runFrame(70224);
                    }
                    if (fast) {
                        // fast-forward: keep every 6th sample so the sound plays sped up instead of being dropped
                        if (kind == 2) {
                            ffN = decimate(adv.audioPtr(), adv.audioCount(), 6, ffN);
                            adv.audioClear();
                        } else {
                            ffN = decimate(gb.audioPtr(), gb.audioCount(), 6, ffN);
                            gb.audioClear();
                        }
                    }
                }
                if (fast && ffN > 0 && sndOk && !mute) { snd.push(FFB, ffN); }

                let play: bool = sndOk && !mute && !paused && !fast;
                if (kind == 2) {
                    let ga: int = adv.audioCount();
                    if (ga > 0) {
                        if (play) { snd.push(adv.audioPtr(), ga); }
                        adv.audioClear();
                    }
                } else {
                    let na: int = gb.audioCount();
                    if (na > 0) {
                        if (play) { snd.push(gb.audioPtr(), na); }
                        gb.audioClear();
                    }
                    rtcAcc = rtcAcc + dt;
                    if (rtcAcc >= 1.0) {
                        let secs: int = rtcAcc as int;
                        gb.rtcAdvance(secs);
                        rtcAcc = rtcAcc - (secs as double);
                    }
                    if (!gb.cgb) {
                        let fb: u8* = gb.framebuffer();
                        let po: int = pal * 12;
                        for (let i: int = 0; i < 23040; i = i + 1) {
                            let s: int = fb[i];
                            let o: int = i * 4;
                            let q: int = po + s * 3;
                            PIX[o] = PAL[q];
                            PIX[o + 1] = PAL[q + 1];
                            PIX[o + 2] = PAL[q + 2];
                            PIX[o + 3] = 255 as u8;
                        }
                    }
                }

                saveAcc = saveAcc + dt;
                if (saveAcc >= 5.0) {
                    saveAcc = 0.0;
                    flushSave(&gb, &adv, kind, savePath.cstr(), false);
                }

                // the previous frame's image was already presented: free it, then make this one
                if (img != 0) { pen.freeImage(img); }
                if (kind == 2) {
                    img = pen.createImage(adv.framebuffer(), 240, 160);   // already RGBA
                } else if (gb.cgb) {
                    img = pen.createImage(gb.framebufferRgba(), 160, 144);   // Game Boy Color: already RGBA
                } else {
                    img = pen.createImage(PIX, 160, 144);
                }
                pen.image(img, ox, oy, w, h);
                if (paused) { pen.textScaled(ox + 10.0, oy + 8.0, "PAUSED", 0xFFFFFFFF, 2.0); }
            } else {
                pen.text(20.0, (BAR_H + 30) as float, status, 0xFFFFFFFF);
                pen.text(20.0, (BAR_H + 56) as float, "Arrows  Z=A  X=B  Enter=Start  Bksp=Select  A=L  S=R", 0xAAAAAAFF);
            }
        }
        app.present();
    }

    flushSave(&gb, &adv, kind, savePath.cstr(), true);
    snd.close();
    ui.destroy();
    app.quit();
    return 0;
}
