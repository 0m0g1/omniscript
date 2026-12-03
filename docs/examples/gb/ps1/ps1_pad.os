// ps1/ps1_pad.os  SIO0: digital pad + one memory card on port 1.
// Registers: 0x1F801040 data, 0x1F801044 stat, 0x1F801048 mode, 0x1F80104A ctrl, 0x1F80104E baud.
// Pad exchange (one byte per write to DATA):  01 -> FF | 42 -> 41 | 00 -> 5A | 00 -> buttons lo | 00 -> buttons hi
// Memory card (first byte 81): 'R' read sector, 'W' write sector, 'S' get id; 128 byte sectors, 1024 sectors = 128 KB.
// Every byte except the last raises an ACK (stat bit 9 + IRQ7 if ctrl bit 12) after a short delay (padStep).

let PAD_BTN: i64 = 0xFFFF;       // bit n = 0 means pressed
let SIO_STAT: i64 = 5;           // bit0 TX ready, bit2 TX idle, bit1 RX not empty, bit7 DSR, bit9 IRQ
let SIO_MODE: i64 = 0;
let SIO_CTRL: i64 = 0;
let SIO_BAUD: i64 = 0;
let PAD_ONLY42: bool = true;    // EXPERIMENT: true = the digital pad ignores every command except 0x42 (answers FF, no ACK), like a pad without config mode
let PAD_IDX: int = 0;
let PAD_RXV: i64 = 255;
let PAD_ACKT: i64 = 0;
let PAD_DSRT: i64 = 0;           // cycles left of the ACK pulse (stat bit 7 DSR is a pulse, bit 9 IRQ stays latched)
let SIO_DEV: int = 0;            // 0 idle, 1 pad, 2 memory card
let LOG_SIO: bool = false;          // DEBUG log switch: pad / SIO lines ('sio:' and 'pad: button'), needs the emulator debug toggle too
let SIOTRACE: int = 0;           // debug: how many more SIO bytes to print (needs QDBG)

// ---- memory card ----
let MC: u8[131072];              // card contents, kept across resets (emu.os loads / saves it)
let MCW: u8[128];                // sector being written
let MC_ON: bool = true;
let MC_DIRTY: bool = false;      // set by a write, cleared by emu.os after it saved the file
let MC_FLAG: i64 = 8;            // bit 3 = directory not read yet (power-on state), cleared by the first write
let MC_I: int = 0;               // index of the next byte of the current card command (1 = command byte), 0 = idle
let MC_CMD: i64 = 0;
let MC_ADDR: i64 = 0;
let MC_CHK: i64 = 0;
let MC_WCHK: i64 = 0;
let MC_PREV: i64 = 0;
let MC_BAD: bool = false;
let MC_RX: i64 = 255;
let MC_ACK: bool = false;

function padReset() => void {
    PAD_BTN = 0xFFFF;
    SIO_STAT = 5;
    SIO_MODE = 0;
    SIO_CTRL = 0;
    SIO_BAUD = 0;
    PAD_IDX = 0;
    PAD_RXV = 255;
    PAD_ACKT = 0;
    PAD_DSRT = 0;
    SIO_DEV = 0;
    MC_I = 0;
    MC_FLAG = 8;                 // card contents (MC) and MC_DIRTY are kept
}

// ---- memory card API for emu.os ----
function mcPtr() => u8* {
    return &MC[0];
}

function mcDirty() => bool {
    return MC_DIRTY;
}

function mcClean() => void {
    MC_DIRTY = false;
}

// blank, formatted card (header "MC", 15 free directory frames, empty broken sector list)
function mcFormat() => void {
    for (let i: int = 0; i < 131072; i = i + 1) { MC[i] = 0 as u8; }
    MC[0] = 0x4D as u8;
    MC[1] = 0x43 as u8;
    MC[127] = 0x0E as u8;
    for (let f: int = 1; f < 16; f = f + 1) {
        let b: int = f * 128;
        MC[b] = 0xA0 as u8;
        MC[b + 8] = 0xFF as u8;
        MC[b + 9] = 0xFF as u8;
        MC[b + 127] = 0xA0 as u8;
    }
    for (let f: int = 16; f < 36; f = f + 1) {
        let b: int = f * 128;
        for (let k: int = 0; k < 4; k = k + 1) { MC[b + k] = 0xFF as u8; }
        MC[b + 8] = 0xFF as u8;
        MC[b + 9] = 0xFF as u8;
        MC[b + 127] = 0 as u8;
    }
    for (let f: int = 36; f < 63; f = f + 1) {
        let b: int = f * 128;
        for (let k: int = 0; k < 128; k = k + 1) { MC[b + k] = 0xFF as u8; }
    }
    for (let k: int = 0; k < 128; k = k + 1) { MC[63 * 128 + k] = MC[k]; }
    MC_DIRTY = false;
}

// one byte of a card command (i = MC_I). Sets MC_RX / MC_ACK and advances MC_I (0 = command finished).
function mcByte(v: i64) => void {
    let i: int = MC_I;
    let rx: i64 = 0;
    let ack: bool = true;
    let nx: int = i + 1;
    if (i == 1) {
        MC_CMD = v;
        rx = MC_FLAG;
        if (v != 0x52 && v != 0x57 && v != 0x53) { ack = false; nx = 0; }
    } else if (i == 2) {
        rx = 0x5A;
    } else if (i == 3) {
        rx = 0x5D;
    } else if (MC_CMD == 0x53) {                      // get id
        if (i == 4) { rx = 0x5C; }
        else if (i == 5) { rx = 0x5D; }
        else if (i == 6) { rx = 0x04; }
        else if (i == 7) { rx = 0; }
        else if (i == 8) { rx = 0; }
        else { rx = 0x80; ack = false; nx = 0; }
    } else if (MC_CMD == 0x52) {                      // read sector
        if (i == 4) {
            MC_ADDR = (v & 255) << 8;
            rx = 0;
        } else if (i == 5) {
            MC_ADDR = MC_ADDR | (v & 255);
            MC_BAD = MC_ADDR >= 1024;
            MC_CHK = ((MC_ADDR >> 8) & 255) ^ (MC_ADDR & 255);
            rx = (MC_ADDR >> 8) & 255;
        } else if (i == 6) {
            rx = 0x5C;
        } else if (i == 7) {
            rx = 0x5D;
        } else if (i == 8) {
            rx = (MC_ADDR >> 8) & 255;
            if (MC_BAD) { rx = 0xFF; }
        } else if (i == 9) {
            rx = MC_ADDR & 255;
            if (MC_BAD) { rx = 0xFF; ack = false; nx = 0; }
        } else if (i <= 137) {
            rx = (MC[(MC_ADDR * 128 + (i - 10)) as int]) as i64;
            MC_CHK = MC_CHK ^ rx;
        } else if (i == 138) {
            rx = MC_CHK;
        } else {
            rx = 0x47;
            ack = false;
            nx = 0;
        }
    } else {                                          // write sector
        if (i == 4) {
            MC_ADDR = (v & 255) << 8;
            rx = 0;
        } else if (i == 5) {
            MC_ADDR = MC_ADDR | (v & 255);
            MC_BAD = MC_ADDR >= 1024;
            MC_CHK = ((MC_ADDR >> 8) & 255) ^ (MC_ADDR & 255);
            rx = (MC_ADDR >> 8) & 255;
            MC_PREV = MC_ADDR & 255;
        } else if (i <= 133) {
            MCW[i - 6] = (v & 255) as u8;
            MC_CHK = MC_CHK ^ (v & 255);
            rx = MC_PREV;
            MC_PREV = v & 255;
        } else if (i == 134) {
            MC_WCHK = v & 255;
            rx = MC_PREV;
        } else if (i == 135) {
            rx = 0x5C;
        } else if (i == 136) {
            rx = 0x5D;
        } else {
            rx = 0x47;
            if (MC_BAD) {
                rx = 0xFF;
            } else if (MC_WCHK != MC_CHK) {
                rx = 0x4E;
            } else {
                for (let k: int = 0; k < 128; k = k + 1) { MC[(MC_ADDR * 128) as int + k] = MCW[k]; }
                MC_FLAG = 0;
                MC_DIRTY = true;
            }
            ack = false;
            nx = 0;
        }
    }
    MC_RX = rx;
    MC_ACK = ack;
    MC_I = nx;
}

// 0 select, 1 L3, 2 R3, 3 start, 4 up, 5 right, 6 down, 7 left, 8 L2, 9 R2, 10 L1, 11 R1, 12 triangle, 13 circle, 14 cross, 15 square
function padSetButton(b: int, pressed: bool) => void {
    let one: i64 = 1;
    let bit: i64 = one << b;
    if (pressed) { PAD_BTN = PAD_BTN & (bit ^ 0xFFFF); }
    else { PAD_BTN = PAD_BTN | bit; }
    if (QDBG != 0 && LOG_SIO) {
        SIOTRACE = 24;
        Console.print("pad: button ");
        printHex(b as i64);
        if (pressed) { Console.print(" down  "); } else { Console.print(" up    "); }
        Console.print("PAD_BTN ");
        printHex(PAD_BTN);
        Console.print("\n");
    }
}

function padWriteByte(v: i64) => void {
    let rx: i64 = 255;
    let ack: bool = false;
    if ((SIO_CTRL & 0x2000) != 0) {
        PAD_IDX = 0;                                  // port 2: nothing connected
        SIO_DEV = 0;
        MC_I = 0;
    } else if (SIO_DEV == 0) {
        if (v == 1) {
            SIO_DEV = 1;
            PAD_IDX = 1;
            ack = true;
        } else if (v == 0x81 && MC_ON) {
            SIO_DEV = 2;
            MC_I = 1;
            ack = true;
        }
    } else if (SIO_DEV == 2) {
        mcByte(v);
        rx = MC_RX;
        ack = MC_ACK;
        if (MC_I == 0) { SIO_DEV = 0; }
    } else if (PAD_IDX == 1) {
        if (PAD_ONLY42 && v != 0x42) {
            PAD_IDX = 0;                              // 43 / 44 / 45 ... : not supported by a digital pad
            SIO_DEV = 0;
        } else {
            rx = 0x41;                                // digital pad id (all commands answered like a poll)
            PAD_IDX = 2;
            ack = true;
        }
    } else if (PAD_IDX == 2) {
        rx = 0x5A;
        PAD_IDX = 3;
        ack = true;
    } else if (PAD_IDX == 3) {
        rx = PAD_BTN & 255;
        PAD_IDX = 4;
        ack = true;
    } else if (PAD_IDX == 4) {
        rx = (PAD_BTN >> 8) & 255;
        PAD_IDX = 0;                                  // last byte: no ACK
        SIO_DEV = 0;
    } else {
        PAD_IDX = 0;
        SIO_DEV = 0;
    }
    if (QDBG != 0 && LOG_SIO && SIOTRACE > 0) {
        SIOTRACE = SIOTRACE - 1;
        Console.print("sio: tx ");
        printHex(v);
        Console.print(" rx ");
        printHex(rx);
        if (ack) { Console.print(" ack"); }
        Console.print("\n");
    }
    PAD_RXV = rx;
    SIO_STAT = SIO_STAT | 2;
    if (ack) { PAD_ACKT = 400; }
}

function padDataRead() => i64 {
    SIO_STAT = SIO_STAT - (SIO_STAT & 2);
    return PAD_RXV;
}

function sioCtrlWrite(v: i64) => void {
    if (QDBG != 0 && LOG_SIO && SIOTRACE > 0) {
        Console.print("sio: ctrl ");
        printHex(v);
        Console.print("\n");
    }
    if ((v & 0x40) != 0) {                            // reset
        SIO_STAT = 5;
        SIO_CTRL = 0;
        SIO_MODE = 0;
        PAD_IDX = 0;
        PAD_ACKT = 0;
        PAD_DSRT = 0;
        SIO_DEV = 0;
        MC_I = 0;
        return;
    }
    if ((v & 0x10) != 0) { SIO_STAT = SIO_STAT - (SIO_STAT & 0x280); }    // ACK: clear IRQ flag (bit 9) and DSR (bit 7)
    if ((v & 2) == 0) { PAD_IDX = 0; PAD_ACKT = 0; SIO_DEV = 0; MC_I = 0; }   // DTR low = deselected
    SIO_CTRL = v & 0xFFEF;
}

function sioRead32(a: i64) => i64 {
    let o: i64 = a & 12;
    if (o == 0) { return padDataRead(); }
    if (o == 4) { return SIO_STAT; }
    if (o == 8) { return SIO_MODE | (SIO_CTRL << 16); }
    return SIO_BAUD << 16;
}

function sioWrite(a: i64, v: i64, w: int) => void {
    let o: i64 = a & 15;
    if (o == 0) { padWriteByte(v & 255); }
    else if (o == 8) {
        SIO_MODE = v & 0xFFFF;
        if (w == 32) { sioCtrlWrite((v >> 16) & 0xFFFF); }
    } else if (o == 10) { sioCtrlWrite(v & 0xFFFF); }
    else if (o == 14) { SIO_BAUD = v & 0xFFFF; }
}

function padStep(cyc: i64) => void {
    if (PAD_DSRT > 0) {
        PAD_DSRT = PAD_DSRT - cyc;
        if (PAD_DSRT <= 0) {
            PAD_DSRT = 0;
            SIO_STAT = SIO_STAT - (SIO_STAT & 0x80);      // ACK pulse over: DSR back to inactive (IRQ bit 9 stays until acked)
        }
    }
    if (PAD_ACKT > 0) {
        PAD_ACKT = PAD_ACKT - cyc;
        if (PAD_ACKT <= 0) {
            PAD_ACKT = 0;
            SIO_STAT = SIO_STAT | 0x280;
            PAD_DSRT = 100;
            if ((SIO_CTRL & 0x1000) != 0) { irqRaise(7); }
        }
    }
}
