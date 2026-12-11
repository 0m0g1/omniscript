// main.os - Omniscript Mini OS (UEFI). The ONLY file with `include` lines; efi_main + frame loop.
// Run from the repo root (mouse = PS/2; do NOT add -device usb-tablet, stock OVMF has no driver for it):
//   .\bin\Release-windows-x86_64\Osengine.exe --target uefi -O 2 --run examples\systems\mini_os\main.os
//
// Include order matters (no hoisting): a file may only call functions from files included BEFORE it.
//   gfx before font (font draws with fillRect); about before term (term calls appName);
//   stubs (files/edit/mon/set) and emu_host before apps.os (the dispatcher calls them); wm.os last (it calls apps.os).
// Paths are relative to the launch folder (the repo root), not to this file.
// First place to look when something fails: the QEMU serial output ("mini_os: ..." and "uefi: ..." lines).

include "standard/1/Serial.os";
include "examples/systems/mini_os/config.os";
include "examples/systems/mini_os/gfx.os";
include "examples/systems/mini_os/font.os";
include "examples/systems/mini_os/mem.os";
include "examples/systems/mini_os/uefi.os";
include "examples/systems/mini_os/input.os";
include "examples/systems/mini_os/ps2.os";
include "examples/systems/mini_os/app_about.os";
include "examples/systems/mini_os/app_term.os";
include "examples/systems/mini_os/app_files.os";
include "examples/systems/mini_os/app_edit.os";
include "examples/systems/mini_os/app_mon.os";
include "examples/systems/mini_os/app_set.os";
include "examples/systems/mini_os/emu_host.os";
include "examples/systems/mini_os/apps.os";
include "examples/systems/mini_os/wm.os";

// ---- PS/2 mouse on the i8042 aux port (QEMU's default pc machine always has one) ----
// Placed here because main.os is included last, so it can use helpers from every file.
// ASSUMPTION: ps2.os provides inb(port) and outb(port, value). If its helpers have other names,
// change only these two wrappers.
function mIn(port: int) => int { return inb(port) as int; }
function mOut(port: int, v: int) => void { outb(port, v); }

let M_PKT: int[3];
let M_IDX: int = 0;
let M_OK: int = 0;
let M_N: int = 0;

function ps2Wait() => void {
    let t: int = 0;
    while ((mIn(0x64) & 2) != 0 && t < 100000) { t = t + 1; }
}

// Sends a byte to the mouse and logs its reply (0xFA = ACK)
function ps2MouseCmd(b: int) => void {
    ps2Wait(); mOut(0x64, 0xD4);
    ps2Wait(); mOut(0x60, b);
    let t: int = 0;
    while ((mIn(0x64) & 1) == 0 && t < 100000) { t = t + 1; }
    let r: int = 0;
    if ((mIn(0x64) & 1) != 0) { r = mIn(0x60); }
    serialWrite(COM1, "ps2m: cmd ");
    serialWriteDec(COM1, b as u64);
    serialWrite(COM1, " -> ");
    serialWriteDec(COM1, r as u64);
    serialWriteln(COM1, " (250 = ACK)");
    if (r == 0xFA) { M_OK = 1; }
}

function ps2MouseInit() => void {
    ps2Wait(); mOut(0x64, 0xA8);    // enable the aux port
    ps2MouseCmd(0xF6);              // defaults
    ps2MouseCmd(0xF4);              // enable streaming
    if (M_OK != 0) {
        HAS_REL = 1;                // turns off the keyboard-cursor fallback
        serialWriteln(COM1, "ps2m: mouse ready");
    } else {
        serialWriteln(COM1, "ps2m: no ACK, keeping keyboard fallback");
    }
}

function ps2MousePoll() => void {
    let guard: int = 0;
    while ((mIn(0x64) & 0x21) == 0x21 && guard < 64) {    // output full AND from the aux port
        guard = guard + 1;
        let b: int = mIn(0x60) & 0xFF;
        if (M_IDX == 0 && (b & 0x08) == 0) { continue; }   // resync: byte 0 has bit 3 set
        M_PKT[M_IDX] = b;
        M_IDX = M_IDX + 1;
        if (M_IDX == 3) {
            M_IDX = 0;
            let dx: int = M_PKT[1];
            let dy: int = M_PKT[2];
            if ((M_PKT[0] & 0x10) != 0) { dx = dx - 256; }
            if ((M_PKT[0] & 0x20) != 0) { dy = dy - 256; }
            if (M_N < 8) {
                serialWrite(COM1, "ps2m: pkt ");
                serialWriteDec(COM1, M_PKT[0] as u64);
                serialWrite(COM1, " ");
                serialWriteDec(COM1, M_PKT[1] as u64);
                serialWrite(COM1, " ");
                serialWriteDec(COM1, M_PKT[2] as u64);
                serialWriteln(COM1, "");
                M_N = M_N + 1;
            }
            if (KBD_CUR == 0) {
                pointerApply(CUR_X + dx * MOUSE_MUL, CUR_Y - dy * MOUSE_MUL, M_PKT[0] & 1);  // PS/2 y points up
            }
        }
    }
}

function mainHalt() => void {
    while (true) {
        asm("hlt");
    }
}

function logDims() => void {
    serialWrite(COM1, "uefi: gop ");
    serialWriteDec(COM1, GOP_W as u64);
    serialWrite(COM1, "x");
    serialWriteDec(COM1, GOP_H as u64);
    serialWrite(COM1, " pitch ");
    serialWriteDec(COM1, GOP_PITCH as u64);
    serialWrite(COM1, "\n");
}

function efi_main(image: void*, systab: void*) => u64 {
    let ok: bool = serialInit(COM1);
    serialWriteln(COM1, "mini_os: start");

    uefiInit(systab as u64);
    U_IMAGE = image as u64;     // used by uefi.os to find the boot volume (M6 files)
    if (uefiGop() == 0) {
        serialWriteln(COM1, "uefi: no GOP, halting");
        mainHalt();
    }
    logDims();

    // backbuffer: width*height u32 pixels
    let bbPages: int = (GOP_W * GOP_H * 4 + 4095) / 4096;
    let bb: u64 = uefiAllocPages(bbPages);
    if (bb == 0) {
        serialWriteln(COM1, "uefi: AllocatePages failed for the backbuffer (check BS slot 5), halting");
        mainHalt();
    }
    serialWriteln(COM1, "uefi: backbuffer ok");

    // 1 MB pool for mem.os
    let pool: u64 = uefiAllocPages(256);
    if (pool == 0) {
        serialWriteln(COM1, "uefi: pool alloc failed (memAlloc will return 0)");
    }
    memInit(pool, 1048576 as u64);

    gfxInit(GOP_FB, GOP_W, GOP_H, GOP_PITCH, bb);
    fontInit();
    inputInit();
    ps2MouseInit();
    if (HAS_ABS != 0) {
        serialWriteln(COM1, "uefi: absolute pointer found");
    }
    if (HAS_REL != 0) {
        serialWriteln(COM1, "uefi: relative pointer found");
    }
    if (HAS_ABS == 0 && HAS_REL == 0) {
        serialWriteln(COM1, "uefi: no pointer, keyboard fallback (arrows move, TAB clicks)");
    }

    wmInit();
    wmOpen(APP_ABOUT);
    wmOpen(APP_TERM);
    serialWriteln(COM1, "mini_os: desktop ready");

    DIRTY = 1;
    let px: int = 0 - 1;
    let py: int = 0 - 1;

    while (true) {
        pollKeyboard();
        ps2MousePoll();
        pollPointer();
        while (evPop() != 0) {
            if (EVO_T == EV_KEY) {
                wmKey(EVO_A, EVO_B);
            }
            if (EVO_T == EV_MDOWN) {
                wmMouse(0, EVO_A, EVO_B);
            }
            if (EVO_T == EV_MUP) {
                wmMouse(1, EVO_A, EVO_B);
            }
            if (EVO_T == EV_MMOVE) {
                wmMouse(2, EVO_A, EVO_B);
            }
        }
        if (REQ_OPEN != 0) {
            let req: int = REQ_OPEN;
            REQ_OPEN = 0;
            wmOpen(req);
        }
        TICKS = TICKS + 1;
        if ((TICKS % 100) == 0) {
            DIRTY = 1;      // clock tick
        }

        if (DIRTY != 0) {
            DIRTY = 0;
            wmCompose();
            gfxPresent();
            gfxDrawCursor(CUR_X, CUR_Y);
            px = CUR_X;
            py = CUR_Y;
        } else {
            if (CUR_X != px || CUR_Y != py) {
                gfxPresentRect(px - 1, py - 1, 16, 16);     // erase the old cursor from the backbuffer
                gfxDrawCursor(CUR_X, CUR_Y);
                px = CUR_X;
                py = CUR_Y;
            }
        }
        uefiStall(10000);       // ~10 ms: no busy spin
    }
    return 0;
}
