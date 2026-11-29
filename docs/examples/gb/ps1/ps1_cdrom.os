// ps1/ps1_cdrom.os  CD-ROM controller: 4-bank register file, parameter / response / data FIFOs, delayed responses.
// No real disc access: sectors are zero filled (hook: cdFillSector). CD_DISC = false answers GetID with "no disc".
// Registers (byte wide): 1800 index/status | 1801 cmd / response | 1802 param / data | 1803 request, IRQ enable / flag.
// Responses are queued (max 4) and delivered one at a time, only while the previous INT flag has been acknowledged.

const CD_D1: i64 = 24000;        // delay of a first response (CPU cycles)
const CD_D2: i64 = 50000;        // delay of a second response
const CD_SEC1X: i64 = 451584;    // cycles per sector at 1x (33868800 / 75)
const CD_SEC2X: i64 = 225792;

let CD_IDX: int = 0;
let CD_IRQEN: int = 0;
let CD_IRQFLAG: int = 0;
let CD_PARAM: u8[16];
let CD_PCNT: int = 0;
let CD_RESP: u8[16];
let CD_RLEN: int = 0;
let CD_RPOS: int = 0;
let CD_DATA: u8[2352];
let CD_DPOS: int = 0;
let CD_DLEN: int = 0;
let CD_SECRDY: bool = false;
let CD_MODE: int = 0;
let CD_READING: bool = false;
let CD_RTIMER: i64 = 0;
let CD_LBA: int = 0;
let CD_DISC: bool = false;
let CD_BUSY: int = 0;
let CDQ_T: i64[4];
let CDQ_INT: int[4];
let CDQ_LEN: int[4];
let CDQ_B: u8[64];
let CDQ_N: int = 0;
let CDQ_LAST: int = -1;

function cdromReset() => void {
    CD_IDX = 0;
    CD_IRQEN = 0;
    CD_IRQFLAG = 0;
    CD_PCNT = 0;
    CD_RLEN = 0;
    CD_RPOS = 0;
    CD_DPOS = 0;
    CD_DLEN = 0;
    CD_SECRDY = false;
    CD_MODE = 0;
    CD_READING = false;
    CD_RTIMER = 0;
    CD_LBA = 0;
    CD_BUSY = 0;
    CDQ_N = 0;
    CDQ_LAST = -1;
}

function bcdToInt(b: int) => int {
    return (b >> 4) * 10 + (b & 15);
}

function cdStat() => int {
    let s: int = 2;                          // motor on
    if (CD_READING) { s = s | 0x20; }
    return s;
}

function cdqNew(delay: i64, intn: int) => void {
    CDQ_LAST = -1;
    if (CDQ_N >= 4) { return; }
    CDQ_T[CDQ_N] = delay;
    CDQ_INT[CDQ_N] = intn;
    CDQ_LEN[CDQ_N] = 0;
    CDQ_LAST = CDQ_N;
    CDQ_N = CDQ_N + 1;
}

function cdqByte(b: int) => void {
    if (CDQ_LAST < 0) { return; }
    let l: int = CDQ_LEN[CDQ_LAST];
    if (l < 16) {
        CDQ_B[CDQ_LAST * 16 + l] = b as u8;
        CDQ_LEN[CDQ_LAST] = l + 1;
    }
}

function cdError(st: int, code: int) => void {
    cdqNew(CD_D1, 5);
    cdqByte(st | 1);
    cdqByte(code);
}

function cdCommand(cmd: int) => void {
    let st: int = cdStat();
    let p0: int = CD_PARAM[0];
    CD_BUSY = 1;
    if (cmd == 0x01) {                                   // GetStat
        cdqNew(CD_D1, 3);
        cdqByte(st);
    } else if (cmd == 0x02) {                            // Setloc mm ss ff (BCD)
        let lba: int = (bcdToInt(p0) * 60 + bcdToInt(CD_PARAM[1])) * 75 + bcdToInt(CD_PARAM[2]) - 150;
        if (lba < 0) { lba = 0; }
        CD_LBA = lba;
        cdqNew(CD_D1, 3);
        cdqByte(st);
    } else if (cmd == 0x06 || cmd == 0x1B) {             // ReadN / ReadS
        if (!CD_DISC) { cdError(st, 0x80); }
        else {
            cdqNew(CD_D1, 3);
            cdqByte(st);
            CD_READING = true;
            if ((CD_MODE & 0x80) != 0) { CD_RTIMER = CD_D1 + CD_SEC2X; } else { CD_RTIMER = CD_D1 + CD_SEC1X; }
        }
    } else if (cmd == 0x03 || cmd == 0x04 || cmd == 0x05 || cmd == 0x0B || cmd == 0x0C || cmd == 0x0D) {
        cdqNew(CD_D1, 3);                                // Play / Forward / Backward / Mute / Demute / Setfilter
        cdqByte(st);
    } else if (cmd == 0x07 || cmd == 0x08 || cmd == 0x15 || cmd == 0x16 || cmd == 0x12 || cmd == 0x1E) {
        CD_READING = false;                              // Standby / Stop / SeekL / SeekP / SetSession / ReadTOC
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqNew(CD_D2, 2);
        cdqByte(2);
    } else if (cmd == 0x09) {                            // Pause
        CD_READING = false;
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqNew(CD_D2, 2);
        cdqByte(2);
    } else if (cmd == 0x0A) {                            // Init
        CD_READING = false;
        CD_MODE = 0x20;
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqNew(CD_D2, 2);
        cdqByte(2);
    } else if (cmd == 0x0E) {                            // Setmode
        CD_MODE = p0;
        cdqNew(CD_D1, 3);
        cdqByte(st);
    } else if (cmd == 0x0F) {                            // Getparam
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqByte(CD_MODE);
        cdqByte(0);
        cdqByte(0);
        cdqByte(0);
    } else if (cmd == 0x10 || cmd == 0x11) {             // GetlocL / GetlocP (zeros)
        cdqNew(CD_D1, 3);
        for (let i: int = 0; i < 8; i = i + 1) { cdqByte(0); }
    } else if (cmd == 0x13) {                            // GetTN: first = last = 1
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqByte(1);
        cdqByte(1);
    } else if (cmd == 0x14) {                            // GetTD
        cdqNew(CD_D1, 3);
        cdqByte(st);
        cdqByte(0);
        cdqByte(2);
    } else if (cmd == 0x19) {                            // Test
        cdqNew(CD_D1, 3);
        if (p0 == 0x20) {                                // BIOS date / version
            cdqByte(0x94);
            cdqByte(0x09);
            cdqByte(0x19);
            cdqByte(0xC0);
        } else { cdqByte(st); }
    } else if (cmd == 0x1A) {                            // GetID
        cdqNew(CD_D1, 3);
        cdqByte(st);
        if (CD_DISC) {
            cdqNew(CD_D2, 2);
            cdqByte(2);
            cdqByte(0);
            cdqByte(0x20);
            cdqByte(0);
            cdqByte(0x53);                               // 'SCEA'
            cdqByte(0x43);
            cdqByte(0x45);
            cdqByte(0x41);
        } else {
            cdqNew(CD_D2, 5);
            cdqByte(0x08);
            cdqByte(0x40);
            for (let i: int = 0; i < 6; i = i + 1) { cdqByte(0); }
        }
    } else {
        cdError(st, 0x40);                               // invalid command
    }
}

// Hook for real disc images: fill CD_DATA[0..2047] with the user data of sector CD_LBA.
function cdFillSector() => void {
    for (let i: int = 0; i < 2352; i = i + 1) { CD_DATA[i] = 0 as u8; }
}

function cdSectorDone() => void {
    cdFillSector();
    CD_SECRDY = true;
    CD_LBA = CD_LBA + 1;
    cdqNew(0, 1);
    cdqByte(cdStat());
}

function cdromStep(cyc: i64) => void {
    if (CD_READING) {
        CD_RTIMER = CD_RTIMER - cyc;
        if (CD_RTIMER <= 0) {
            if ((CD_MODE & 0x80) != 0) { CD_RTIMER = CD_RTIMER + CD_SEC2X; } else { CD_RTIMER = CD_RTIMER + CD_SEC1X; }
            cdSectorDone();
        }
    }
    if (CDQ_N > 0) {
        CDQ_T[0] = CDQ_T[0] - cyc;
        if (CDQ_T[0] <= 0 && (CD_IRQFLAG & 7) == 0) {
            CD_RLEN = CDQ_LEN[0];
            CD_RPOS = 0;
            for (let i: int = 0; i < 16; i = i + 1) { CD_RESP[i] = CDQ_B[i]; }
            CD_IRQFLAG = CDQ_INT[0];
            for (let k: int = 1; k < CDQ_N; k = k + 1) {
                CDQ_T[k - 1] = CDQ_T[k];
                CDQ_INT[k - 1] = CDQ_INT[k];
                CDQ_LEN[k - 1] = CDQ_LEN[k];
                for (let i: int = 0; i < 16; i = i + 1) { CDQ_B[(k - 1) * 16 + i] = CDQ_B[k * 16 + i]; }
            }
            CDQ_N = CDQ_N - 1;
            CD_BUSY = 0;
            if ((CD_IRQFLAG & CD_IRQEN) != 0) { irqRaise(2); }
        }
    }
}

function cdromStatus() => int {
    let s: int = CD_IDX;
    if (CD_PCNT == 0) { s = s | 8; }
    if (CD_PCNT < 16) { s = s | 16; }
    if (CD_RPOS < CD_RLEN) { s = s | 32; }
    if (CD_DPOS < CD_DLEN) { s = s | 64; }
    if (CD_BUSY != 0) { s = s | 128; }
    return s;
}

function cdromRead(a: i64) => i64 {
    let r: int = (a & 3) as int;
    if (r == 0) { return cdromStatus() as i64; }
    if (r == 1) {
        if (CD_RPOS < CD_RLEN) {
            let v: int = CD_RESP[CD_RPOS];
            CD_RPOS = CD_RPOS + 1;
            return v as i64;
        }
        return 0;
    }
    if (r == 2) {
        if (CD_DPOS < CD_DLEN) {
            let v: int = CD_DATA[CD_DPOS];
            CD_DPOS = CD_DPOS + 1;
            return v as i64;
        }
        return 0;
    }
    if ((CD_IDX & 1) == 0) { return (CD_IRQEN | 0xE0) as i64; }
    return (CD_IRQFLAG | 0xE0) as i64;
}

function cdromWrite(a: i64, v: i64) => void {
    let r: int = (a & 3) as int;
    let b: int = (v & 255) as int;
    if (r == 0) {
        CD_IDX = b & 3;
        return;
    }
    if (CD_IDX == 0) {
        if (r == 1) {
            cdCommand(b);
            CD_PCNT = 0;
        } else if (r == 2) {
            if (CD_PCNT < 16) {
                CD_PARAM[CD_PCNT] = b as u8;
                CD_PCNT = CD_PCNT + 1;
            }
        } else {                                         // request register: bit 7 = load data FIFO
            if ((b & 0x80) != 0) {
                if (CD_SECRDY) {
                    CD_DPOS = 0;
                    if ((CD_MODE & 0x20) != 0) { CD_DLEN = 2340; } else { CD_DLEN = 2048; }
                }
            } else {
                CD_DPOS = 0;
                CD_DLEN = 0;
            }
        }
    } else if (CD_IDX == 1) {
        if (r == 2) {
            CD_IRQEN = b & 0x1F;
            if ((CD_IRQFLAG & CD_IRQEN) != 0) { irqRaise(2); }
        } else if (r == 3) {
            CD_IRQFLAG = CD_IRQFLAG & ((b & 31) ^ 31);   // acknowledge
            if ((b & 0x40) != 0) { CD_PCNT = 0; }
        }
    }
    // index 2 / 3: volume registers, ignored
}

// DMA channel 3: next 32 bit word of the sector data FIFO
function cdromDmaWord() => i64 {
    if (CD_DLEN == 0) { return 0; }
    let w: i64 = 0;
    for (let k: int = 0; k < 4; k = k + 1) {
        let idx: int = CD_DPOS + k;
        if (idx < CD_DLEN) { w = w | ((CD_DATA[idx] as i64) << (k * 8)); }
    }
    CD_DPOS = CD_DPOS + 4;
    if (CD_DPOS > CD_DLEN) { CD_DPOS = CD_DLEN; }
    return w;
}
