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
let CD_REQ: int = 0;             // last value written to the request register (bit 7 = BFRD)
let CD_FIFOLEN: int = 0;         // size of the sector currently latched in CD_FIFO
let CD_MODE: int = 0;
let CD_READING: bool = false;
let CD_RTIMER: i64 = 0;
let CD_LBA: int = 0;
let CD_DISC: bool = false;
let CD_BUSY: int = 0;
let CD_STR_LOG: bool = false;   // DEBUG: set true to print one line per movie sector (the STR header trace)
let CD_STRN: int = 0;            // DEBUG: STR header trace lines printed
let CD_XAF_FILE: int = 0;         // Setfilter file / channel (XA-ADPCM filter, used when mode bit 3 is set)
let CD_XAF_CHAN: int = 0;
let CD_XASKIP: int = 0;          // XA audio sectors dropped (debug)
let CD_LOST: int = 0;            // sectors that arrived while the previous one was never requested by the game (debug)
let CD_FIFO: u8[2352];           // host-side data FIFO: a copy of the sector taken when the game requests it (BFRD)
let CD_SLOG: int = 0;            // CD_STR_LOG: mode / submode change lines printed
let CD_LASTSUB: int = -1;
let CD_LASTMODE: int = -1;
let CD_LASTDROP: bool = false;
let CD_SDUMP: int = 0;           // DEBUG: STR sectors dumped (STRS/STRD lines, frames <= 0x12)
let CD_FSUMN: int = 0;           // DEBUG: STRF lines printed
let CDQ_T: i64[4];
let CDQ_INT: int[4];
let CDQ_LEN: int[4];
let CDQ_B: u8[64];
let CDQ_N: int = 0;
let CDQ_LAST: int = -1;

// Debug trace: true = print every CD command, response and the first sectors to the console.
let CD_TRACE: bool = true;
let CD_HOLD_UNREAD: bool = true;   // FIX/EXPERIMENT: do not deliver the next sector while the game has not read the previous one (no overwrite)
let CD_HOLDCYC: i64 = 0;          // cycles the next sector has been held back because the game has not read the previous one
let CD_DMAHOLD: i64 = 0;         // update 45: cycles a sector has been delayed because DMA1 (MDEC-out) was armed
let CD_DMAHOLD_N: int = 0;
const CD_DMAHOLD_MAX: i64 = 600000; // about 1.06 frames: DMA1 unstuck (1 frame) frees it before this
const CD_HOLD_MAX: i64 = 1500000;  // after this long (about 2.6 PS1 frames) the next sector is delivered anyway, like real hardware (the unread one is overwritten)
let CD_HOLDOVR: int = 0;
let CD_RSKN: int = 0;             // DEBUG (FF7): CDREAD / CDSKIP lines printed (cap 400)

// DEBUG sector dump (frames <= 0x12). STRS = sector as read from the image + checksum, STRD = its 2016 payload bytes (after the 32 byte STR header),
// STRF = checksum of the FIFO copy the game gets when it writes REQUEST 0x80 (must equal the STRS sum of the same frame/sector).
function cdSumData() => int {
    let sm: int = 0;
    for (let i: int = 0; i < 2340; i = i + 1) { sm = (sm + (CD_DATA[i] as int) * ((i % 251) + 1)) & 0x7FFFFFFF; }
    return sm;
}

function cdSumFifo() => int {
    let sm: int = 0;
    for (let i: int = 0; i < 2340; i = i + 1) { sm = (sm + (CD_FIFO[i] as int) * ((i % 251) + 1)) & 0x7FFFFFFF; }
    return sm;
}

function cdStrsLine(tag: char*, lba: int, frn: int, sno: int, nsc: int, sm: int) => void {
    let t: Str.String;
    t.append(tag);
    t.append(" lba "); t.appendInt(lba);
    t.append(" frame "); t.appendInt(frn);
    t.append(" sno "); t.appendInt(sno);
    t.append(" nsec "); t.appendInt(nsc);
    t.append(" sum "); t.appendInt(sm);
    Console.println(t.cstr());
}

function cdStrdLine(frn: int, sno: int, off: int) => void {
    // no Str.String here: it cannot hold a long line. Words are printed big-endian = bytes in file order.
    Console.print("STRD "); printHex(frn as i64);
    Console.print(" "); printHex(sno as i64);
    Console.print(" "); printHex(off as i64);
    Console.print(" ");
    for (let j: int = 0; j < 504; j = j + 4) {
        if (off + j < 2016) {
            let b: int = 44 + off + j;
            let w: i64 = ((CD_DATA[b] as i64) << 24) | ((CD_DATA[b + 1] as i64) << 16) | ((CD_DATA[b + 2] as i64) << 8) | (CD_DATA[b + 3] as i64);
            printHex(w);
        }
    }
    Console.print("\n");
}


// Always-on event ring (last 64 CD / DMA events), printed by the freeze report. Cheap: four array writes per event.
// t: 1 INT delivered (a=flag b=resp0) | 2 ACK write (a=value b=flag before) | 3 REQUEST write (a=value b=sector unread, d=dlen after)
//    4 XA sector dropped (a=lba b=submode d=mode) | 5 STR sector delivered (a=lba b=frame d=sec|nsec<<8|submode<<16)
//    6 other sector delivered (a=lba b=first word d=submode) | 7 IRQEN write (a=value) | 8 command (a=cmd b=params)
//    9 DMA3 run (a=madr b=words d=dpos)
let CDE_T: int[64];
let CDE_A: int[64];
let CDE_B: int[64];
let CDE_D: int[64];
let CDE_C: i64[64];
let CDE_N: int = 0;
let CDE_CYC: i64 = 0;

function cdEv(t: int, a: int, b: int, d: int) => void {
    let i: int = CDE_N & 63;
    CDE_T[i] = t;
    CDE_A[i] = a;
    CDE_B[i] = b;
    CDE_D[i] = d;
    CDE_C[i] = CDE_CYC;
    CDE_N = CDE_N + 1;
}

function cdEvDump() => void {
    Console.print("CD event ring (oldest first; cyc in 1000s; total events "); printHex(CDE_N as i64); Console.print(")\n");
    let n: int = CDE_N;
    if (n > 64) { n = 64; }
    for (let k: int = 0; k < n; k = k + 1) {
        let i: int = (CDE_N - n + k) & 63;
        Console.print("ev t="); printHex(CDE_T[i] as i64);
        Console.print(" a="); printHex(CDE_A[i] as i64);
        Console.print(" b="); printHex(CDE_B[i] as i64);
        Console.print(" d="); printHex(CDE_D[i] as i64);
        Console.print(" cyc="); printHex(CDE_C[i] / 1000);
        Console.print("\n");
    }
}


// First 16 sectors that were overwritten before the game read them (CD_LOST), with their STR frame / sector numbers.
let CDL_N: int = 0;
let CDL_LBA: int[16];
let CDL_FR: int[16];
let CDL_SNO: int[16];
let CDL_EV: int[16];
let CD_PLBA: int = 0 - 1;           // previously delivered sector: lba / STR frame / STR sector number
let CD_PFR: int = 0 - 1;
let CD_PSNO: int = 0 - 1;
let CD_CODEDUMP: bool = false;
let CD_RINGDUMP: bool = false;
// DEBUG (FF7 movie ring, game addresses from the code dump): write idx [8009C548], read idx [8009C550], ring base [8009C6D4],
// slot = base + idx * 0x20, status halfword at slot + 0 (0 free, 1, 2 frame complete, 4 being decoded).
function ramH(a: i64) => i64 {
    let w: i64 = ram32r(a & 0xFFFFFFFC);
    if ((a & 2) != 0) { return (w >> 16) & 65535; }
    return w & 65535;
}
function cdRingState(full: bool) => void {
    let base: i64 = ram32r(0x8009C6D4);
    let wi: i64 = ram32r(0x8009C548);
    let ri: i64 = ram32r(0x8009C550);
    Console.print(" widx="); Console.print(wi as int);
    Console.print(" ridx="); Console.print(ri as int);
    Console.print(" wstat="); Console.print(ramH(base + wi * 32) as int);
    Console.print(" rstat="); Console.print(ramH(base + ri * 32) as int);
    if (full) {
        Console.print(" base="); printHex(base);
        Console.print(" C6C8="); Console.print(ram32r(0x8009C6C8) as int);
        Console.print(" C6C0="); Console.print(ram32r(0x8009C6C0) as int);
        Console.print(" ring:");
        for (let k: int = 0; k < 36; k = k + 1) { Console.print(" "); Console.print(ramH(base + (k as i64) * 32) as int); }
    }
}

let CD_CODE2: bool = false;
// DEBUG (update 37): once, dump the game's CD interrupt dispatcher 8003E460..8003EF00 ("CODE2 addr word")
function cdCodeDump2() => void {
    if (CD_CODE2) { return; }
    CD_CODE2 = true;
    for (let i: int = 0; i < 680; i = i + 1) {
        let a: i64 = 0x8003E460 + (i as i64) * 4;
        Console.print("CODE2 "); printHex(a); Console.print(" "); printHex(ram32r(a)); Console.print("\n");
    }
}
let CD_CODE3: bool = false;
function cdDump3(a0: i64, n: int) => void {
    for (let i: int = 0; i < n; i = i + 1) {
        let a: i64 = a0 + (i as i64) * 4;
        Console.print("CODE3 "); printHex(a); Console.print(" "); printHex(ram32r(a)); Console.print("\n");
    }
}
// DEBUG (update 38): once, dump the CD IRQ caller 8003F9C0.., helper 8003D200.., poll caller 80035DB0.., ready callback 80040CA8..
function cdCodeDump3() => void {
    if (CD_CODE3) { return; }
    CD_CODE3 = true;
    cdDump3(0x8003F9C0, 144);
    cdDump3(0x8003D200, 64);
    cdDump3(0x80035DB0, 24);
    cdDump3(0x80040CA8, 104);
}
let CD_DLVN: int = 0;
let CD_TRW: bool = false;      // DEBUG (update 35): trace CD register accesses between the delivery of lba 295622 and the next sector
let CD_IOTRN: int = 0;
function cdIoTrace(tag: char*, a: i64, v: i64) => void {
    if (!CD_TRW || CD_IOTRN >= 260) { return; }
    CD_IOTRN = CD_IOTRN + 1;
    Console.print("CDIO "); Console.print(tag); Console.print(" a="); printHex(a); Console.print(" idx="); Console.print(CD_IDX);
    Console.print(" v="); printHex(v); Console.print(" pc="); printHex(PCUR); Console.print(" sr="); printHex(SR);
    Console.print(" fr="); printHex(FRAMES as i64); Console.print(" flag="); Console.print(CD_IRQFLAG); Console.print(" istat="); printHex(ISTAT);
    Console.print(" busy95D80="); Console.print(ram32r(0x80095D80) as int); Console.print(" st51A04="); Console.print(ram32r(0x80051A04) as int); Console.print("\n");
}
// update 46: ring of the last 24 delivered STR sectors, printed at the first CDSKIP (CDHIST lines)
let CDH_N: int = 0;
let CDH_DONE: bool = false;
let CDH_LBA: int[24]; let CDH_FR: int[24]; let CDH_SNO: int[24]; let CDH_GFR: int[24];
let CDH_D1P: int[24]; let CDH_D1R: int[24]; let CDH_DMAC1: int[24]; let CDH_ST: int[24];
let CDH_WI: int[24]; let CDH_RI: int[24]; let CDH_WS: int[24]; let CDH_RS: int[24];
let CDH_HOLD: int[24]; let CDH_PC: int[24]; let CDH_NMB: int[24];
function cdHistAdd() => void {
    let k: int = CDH_N % 24;
    CDH_N = CDH_N + 1;
    let base: i64 = ram32r(0x8009C6D4);
    let wi: i64 = ram32r(0x8009C548);
    let ri: i64 = ram32r(0x8009C550);
    CDH_LBA[k] = CD_PLBA; CDH_FR[k] = CD_PFR; CDH_SNO[k] = CD_PSNO; CDH_GFR[k] = FRAMES as int;
    CDH_D1P[k] = 0; if (DMA1PEND) { CDH_D1P[k] = 1; }
    CDH_D1R[k] = DMA1REM as int; CDH_DMAC1[k] = DMAC[1] as int; CDH_ST[k] = ram32r(0x80051A04) as int;
    CDH_WI[k] = wi as int; CDH_RI[k] = ri as int;
    CDH_WS[k] = ramH(base + wi * 32) as int; CDH_RS[k] = ramH(base + ri * 32) as int;
    CDH_HOLD[k] = CD_DMAHOLD_N; CDH_PC[k] = PCUR as int; CDH_NMB[k] = MDEC_NMB as int;
}
function cdHistDump() => void {
    let n: int = CDH_N; if (n > 24) { n = 24; }
    for (let j: int = 0; j < n; j = j + 1) {
        let k: int = (CDH_N - n + j) % 24;
        Console.print("CDHIST lba="); Console.print(CDH_LBA[k]); Console.print(" strfr="); Console.print(CDH_FR[k]);
        Console.print(" sno="); Console.print(CDH_SNO[k]); Console.print(" gfr="); printHex(CDH_GFR[k] as i64);
        Console.print(" pc="); printHex(CDH_PC[k] as i64); Console.print(" d1pend="); Console.print(CDH_D1P[k]);
        Console.print(" d1rem="); Console.print(CDH_D1R[k]); Console.print(" dmac1="); printHex(CDH_DMAC1[k] as i64);
        Console.print(" st51A04="); Console.print(CDH_ST[k]); Console.print(" widx="); Console.print(CDH_WI[k]);
        Console.print(" ridx="); Console.print(CDH_RI[k]); Console.print(" wstat="); Console.print(CDH_WS[k]);
        Console.print(" rstat="); Console.print(CDH_RS[k]); Console.print(" dmaholds="); Console.print(CDH_HOLD[k]);
        Console.print(" nmb="); Console.print(CDH_NMB[k]); Console.print("\n");
    }
    deDump();
}
// DEBUG (update 34): state at the moment a movie sector is DELIVERED (INT1 queued), not at overwrite time.
function cdDeliverDbg() => void {
    if (CD_PFR >= 0) { cdHistAdd(); }
}
// DEBUG (FF7): once, at the first skipped movie sector, print the game code of its CD ready callback / poll routine (80040B80..80040F00)
function cdCodeDump() => void {
    if (CD_CODEDUMP) { return; }
    CD_CODEDUMP = true;
    Console.print("CODEDUMP 80040B80\n");
    for (let i: int = 0; i < 224; i = i + 1) {
        let a: i64 = 0x80040B80 + (i as i64) * 4;
        Console.print("CODE "); printHex(a); Console.print(" "); printHex(ram32r(a)); Console.print("\n");
    }
}
function cdRsk(tag: char*, isSkip: bool) => void {
    if (CD_PFR < 0) { return; }          // only STR (movie) sectors; boot reads would use up the cap
    if (!isSkip) { return; }             // update 46: CDREAD lines used up the cap before the freeze; history ring is printed at the first skip instead
    if (CD_RSKN >= 600) { return; }
    CD_RSKN = CD_RSKN + 1;
    Console.print(tag); Console.print(" lba="); Console.print(CD_PLBA);
    Console.print(" frame="); Console.print(CD_PFR);
    Console.print(" sno="); Console.print(CD_PSNO);
    Console.print(" pc="); printHex(PCUR);
    Console.print(" fr="); printHex(FRAMES as i64);
    Console.print(" istat="); printHex(ISTAT);
    Console.print(" imask="); printHex(IMASK);
    Console.print(" sr="); printHex(SR);
    Console.print(" cdirqen="); Console.print(CD_IRQEN);
    Console.print(" cdflag="); Console.print(CD_IRQFLAG);
    Console.print(" req="); Console.print(CD_REQ);
    Console.print(" int2raised="); Console.print(IRQ_RAISED[2]);
    let full: bool = false;
    if (!CD_RINGDUMP && isSkip) { full = true; CD_RINGDUMP = true; }
    cdRingState(full);
    Console.print("\n");
}          // times the hold timed out (debug)
let CD_STRD_LOG: bool = false;   // DEBUG: also print the STRD payload hex dumps (very long lines); needs CD_STR_LOG
let CD_TRN: int = 0;             // sector / INT1 lines printed so far (capped so the log stays readable)
let CD_OPENERR: bool = false;
let CD_PATHBUF: u8[300];         // own copy of the image path (the caller's String may be freed)

function cdHex(s: Str.String*, v: int) => void {
    s.appendInt(v);      // workaround: the old appendChar(hx[...]) printed 0 for every value (decimal output)
}

function cdLostDump() => void {
    Console.print("CD lost sectors total "); printHex(CD_LOST as i64); Console.print(" (first 16: lba frame sector ring-event#)\n");
    let n: int = CDL_N;
    if (n > 16) { n = 16; }
    for (let i: int = 0; i < n; i = i + 1) {
        Console.print("lost lba="); printHex(CDL_LBA[i] as i64);
        Console.print(" frame="); printHex(CDL_FR[i] as i64);
        Console.print(" sno="); printHex(CDL_SNO[i] as i64);
        Console.print(" ev="); printHex(CDL_EV[i] as i64);
        Console.print("\n");
    }
}


// One-shot snapshot at the FIRST overwritten sector (CD_SECRDY still set when the next sector arrives).
let CD_SNAP_DONE: bool = false;
function cdLostSnapshot() => void {
    if (CD_SNAP_DONE) { return; }
    CD_SNAP_DONE = true;
    Console.print("LOSTSNAP prev lba="); printHex(CD_PLBA as i64);
    Console.print(" frame="); printHex(CD_PFR as i64);
    Console.print(" sno="); printHex(CD_PSNO as i64);
    Console.print(" | new lba="); printHex(CD_LBA as i64);
    Console.print("\n");
    Console.print("LOSTSNAP pc="); printHex(PCUR);
    Console.print(" istat="); printHex(ISTAT);
    Console.print(" imask="); printHex(IMASK);
    Console.print(" cdflag="); printHex(CD_IRQFLAG as i64);
    Console.print(" cden="); printHex(CD_IRQEN as i64);
    Console.print(" req="); printHex(CD_REQ as i64);
    Console.print(" q="); printHex(CDQ_N as i64);
    Console.print(" cdRaises="); printHex(irqCdRaises);
    Console.print(" cdCoalesced="); printHex(irqCdCoalesced);
    Console.print(" ring8009C550="); printHex(busRead32(0x8009C550));
    Console.print("\n");
    cdEvDump();
}

// CD hang trace ("DBG" lines). Armed and refilled by every CD Init, with its own line budget.
let LOG_CDDBG: bool = false;       // DEBUG log switch: 'DBG ...' lines, 'DBG FRAME' samples and the CODE dumps armed by every CD Init
let DBG_ON: bool = false;
let DBG_N: int = 0;
let DBG_HELD: bool = false;
let DBG_FR: int = 0;

function dbgLine(tag: char*, a: i64, b: i64) => void {
    if (DBG_N <= 0) { return; }
    DBG_N = DBG_N - 1;
    Console.print("DBG ");
    Console.print(tag);
    Console.print("  a=");
    printHex(a);
    Console.print(" b=");
    printHex(b);
    Console.print("  pc=");
    printHex(PCUR);
    Console.print("  istat=");
    printHex(ISTAT);
    Console.print(" imask=");
    printHex(IMASK);
    Console.print(" en=");
    printHex(CD_IRQEN as i64);
    Console.print(" flag=");
    printHex(CD_IRQFLAG as i64);
    Console.print(" q=");
    printHex(CDQ_N as i64);
    Console.print("\n");
}

function cdromReset() => void {
    DBG_ON = false;
    DBG_N = 0;
    DBG_HELD = false;
    DBG_FR = 0;
    CD_IDX = 0;
    CD_IRQEN = 0;
    CD_IRQFLAG = 0;
    CD_PCNT = 0;
    CD_RLEN = 0;
    CD_RPOS = 0;
    CD_DPOS = 0;
    CD_DLEN = 0;
    CD_SECRDY = false;
    CD_REQ = 0;
    CD_FIFOLEN = 0;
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

function intToBcd(v: int) => int {
    return ((v / 10) << 4) | (v % 10);
}

function cdCommand(cmd: int) => void {
    let st: int = cdStat();
    let p0: int = CD_PARAM[0];
    CD_BUSY = 1;
    cdEv(8, cmd, p0, CD_PCNT);
    if (cmd == 0x0A && LOG_CDDBG) {
        DBG_ON = true;
        DBG_N = 400;
        DBG_FR = 0;
    }
    // a = command, b = parameters packed as p0 p1 p2 (Setmode: p0 is the NEW mode)
    let pk: i64 = 0;
    for (let i: int = 0; i < CD_PCNT && i < 3; i = i + 1) { pk = pk | ((CD_PARAM[i] as i64) << ((2 - i) * 8)); }
    if (CD_PCNT == 1) { pk = CD_PARAM[0] as i64; }
    dbgLine("CMD", cmd as i64, pk);
    if (CD_TRACE) {
        let t: Str.String;
        t.append("cd cmd ");
        cdHex(&t, cmd);
        t.append("  params:");
        for (let i: int = 0; i < CD_PCNT; i = i + 1) {
            t.append(" ");
            cdHex(&t, CD_PARAM[i]);
        }
        Console.println(t.cstr());
    }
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
        if (cmd == 0x0D) { CD_XAF_FILE = CD_PARAM[0] as int; CD_XAF_CHAN = CD_PARAM[1] as int; }   // Setfilter file, channel
        if (cmd == 0x0B) { XA_MUTE = true; }                                                       // Mute
        if (cmd == 0x0C) { XA_MUTE = false; }                                                      // Demute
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
        CD_SECRDY = false;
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
    } else if (cmd == 0x10 || cmd == 0x11) {             // GetlocL / GetlocP
        let absLba: int = CD_LBA + 150;
        let ff: int = absLba % 75;
        let ss: int = (absLba / 75) % 60;
        let mm: int = absLba / 4500;
        cdqNew(CD_D1, 3);
        if (cmd == 0x11) {
            cdqByte(1);                                  // track 1 (BCD)
            cdqByte(1);                                  // index 1 (BCD)
            cdqByte(intToBcd(mm));                       // track-relative mm
            cdqByte(intToBcd(ss));                       // track-relative ss
            cdqByte(intToBcd(ff));                       // track-relative ff
            cdqByte(intToBcd(mm));                       // absolute amm
            cdqByte(intToBcd(ss));                       // absolute ass
            cdqByte(intToBcd(ff));                       // absolute aff
        } else {
            cdqByte(intToBcd(mm));                       // header mm
            cdqByte(intToBcd(ss));                       // header ss
            cdqByte(intToBcd(ff));                       // header ff
            cdqByte(2);                                  // mode 2
            cdqByte(0);                                  // subheader file
            cdqByte(0);                                  // subheader channel
            cdqByte(0);                                  // subheader submode
            cdqByte(0);                                  // subheader coding
        }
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

// Disc image: .iso (2048 bytes / sector) or raw .bin (2352 bytes / sector, mode 2 form 1 user data at +24).
// The file is opened per sector (75 per second at most), so no global File struct is needed.
let CD_PATH: char* = "";
let CD_RAW: bool = false;

function cdromInsert(path: char*, raw: bool) => bool {
    let f: IO.File;
    if (!f.open(path, IO.MODE_READ)) { return false; }
    f.close();
    let n: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = path[n];
        if (c == 0 || n >= 299) {
            go = false;
        } else {
            CD_PATHBUF[n] = c as u8;
            n = n + 1;
        }
    }
    CD_PATHBUF[n] = 0 as u8;
    CD_PATH = (&CD_PATHBUF[0]) as char*;
    CD_RAW = raw;
    CD_DISC = true;
    return true;
}

function cdromEject() => void {
    CD_DISC = false;
    CD_READING = false;
}

// fills CD_DATA with sector CD_LBA: 2048 user bytes, or (mode bit 5, raw image) the 2340 bytes after the sync pattern
function cdFillSector() => void {
    for (let i: int = 0; i < 2352; i = i + 1) { CD_DATA[i] = 0 as u8; }
    if (!CD_DISC) { return; }
    let f: IO.File;
    if (!f.open(CD_PATH, IO.MODE_READ)) {
        if (CD_TRACE && !CD_OPENERR) { CD_OPENERR = true; Console.println("cd: cannot open the disc image, sectors are zero"); }
        return;
    }
    let lba: i64 = CD_LBA as i64;
    if (CD_RAW) {
        if ((CD_MODE & 0x20) != 0) {
            f.seek(lba * 2352 + 12, IO.SEEK_SET);
            f.readBytes(&CD_DATA[0] as void*, 2340 as u64);
        } else {
            f.seek(lba * 2352 + 24, IO.SEEK_SET);
            f.readBytes(&CD_DATA[0] as void*, 2048 as u64);
        }
    } else {
        f.seek(lba * 2048, IO.SEEK_SET);
        f.readBytes(&CD_DATA[0] as void*, 2048 as u64);
    }
    f.close();
}

// submode byte (file / channel / submode / coding subheader) of sector CD_LBA, read WITHOUT touching CD_DATA
function cdPeekSubmode() => int {
    if (!CD_DISC) { return 0; }
    let f: IO.File;
    if (!f.open(CD_PATH, IO.MODE_READ)) { return 0; }
    let b: u8[4];
    let lba: i64 = CD_LBA as i64;
    f.seek(lba * 2352 + 18, IO.SEEK_SET);
    f.readBytes(&b[0] as void*, 1 as u64);
    f.close();
    return b[0] as int;
}

// Reads the whole raw sector CD_LBA and sends it to the SPU XA decoder (honours the Setfilter file / channel when mode bit 3 is set).
function cdXaFeed() => void {
    if (!CD_DISC) { return; }
    let f: IO.File;
    if (!f.open(CD_PATH, IO.MODE_READ)) { return; }
    let lba: i64 = CD_LBA as i64;
    f.seek(lba * 2352, IO.SEEK_SET);
    f.readBytes(&XA_SEC[0] as void*, 2352 as u64);
    f.close();
    if ((CD_MODE & 0x08) != 0) {
        if ((XA_SEC[16] as int) != CD_XAF_FILE || (XA_SEC[17] as int) != CD_XAF_CHAN) { return; }
    }
    spuXaDecode();
}

function cdSectorDone() => void {
    // XA-ADPCM enabled (mode bit 6): audio sectors (subheader submode bit 2) go to the sound chip on real hardware and are
    // never delivered to the host (no INT1), whatever the sector-size bit (5) says. A movie that reads 2048 byte sectors with
    // XA on (mode 0x48 / 0xC8 ...) relies on this: without it the game's frame assembly swallows audio sectors as video data.
    // Raw images only (the submode byte is read from the file without touching CD_DATA).
    let sub: int = 0;
    let dropIt: bool = false;
    if (CD_RAW && ((CD_MODE & 0x40) != 0 || CD_STR_LOG)) { sub = cdPeekSubmode(); }
    if (CD_RAW && (CD_MODE & 0x40) != 0 && (sub & 4) != 0) { dropIt = true; }
    if (CD_STR_LOG && CD_RAW && CD_SLOG < 40 && (sub != CD_LASTSUB || CD_MODE != CD_LASTMODE || dropIt != CD_LASTDROP)) {
        CD_SLOG = CD_SLOG + 1;
        CD_LASTSUB = sub;
        CD_LASTMODE = CD_MODE;
        CD_LASTDROP = dropIt;
        let tm: Str.String;
        tm.append("cd sector lba ");
        tm.appendInt(CD_LBA);
        tm.append(" mode ");
        cdHex(&tm, CD_MODE);
        tm.append(" submode ");
        cdHex(&tm, sub);
        if (dropIt) { tm.append(" -> XA audio, dropped"); } else { tm.append(" -> delivered"); }
        Console.println(tm.cstr());
    }
    if (dropIt) {
        cdXaFeed();
        cdEv(4, CD_LBA, sub, CD_MODE);
        CD_XASKIP = CD_XASKIP + 1;
        CD_LBA = CD_LBA + 1;
        return;
    }
    cdFillSector();
    // STR header: at CD_DATA[12] for 2340 byte sectors (header + subheader come first), at CD_DATA[0] for 2048 byte sectors
    let hb: int = 0;
    if ((CD_MODE & 0x20) != 0) { hb = 12; sub = CD_DATA[6] as int; }
    let magic: int = (CD_DATA[hb] as int) | ((CD_DATA[hb + 1] as int) << 8);
    if (magic == 0x0160) {
        let sno: int = (CD_DATA[hb + 4] as int) | ((CD_DATA[hb + 5] as int) << 8);
        let nsc: int = (CD_DATA[hb + 6] as int) | ((CD_DATA[hb + 7] as int) << 8);
        let frn: int = (CD_DATA[hb + 8] as int) | ((CD_DATA[hb + 9] as int) << 8);
        cdEv(5, CD_LBA, frn, sno | (nsc << 8) | ((sub & 255) << 16));
    } else {
        cdEv(6, CD_LBA, magic, sub);
    }
    if (CD_TRACE && CD_TRN < 30) {
        let t: Str.String;
        t.append("cd sector lba ");
        t.appendInt(CD_LBA);
        t.append("  data:");
        for (let i: int = 0; i < 8; i = i + 1) {
            t.append(" ");
            cdHex(&t, CD_DATA[i]);
        }
        Console.println(t.cstr());
    }
    if (CD_STR_LOG && CD_RAW && CD_STRN < 400 && magic == 0x0160) {
        CD_STRN = CD_STRN + 1;
        let w0: int = (CD_DATA[hb] as int) | ((CD_DATA[hb + 1] as int) << 8);
        let w1: int = (CD_DATA[hb + 2] as int) | ((CD_DATA[hb + 3] as int) << 8);
        let si: int = (CD_DATA[hb + 4] as int) | ((CD_DATA[hb + 5] as int) << 8);
        let sc: int = (CD_DATA[hb + 6] as int) | ((CD_DATA[hb + 7] as int) << 8);
        let fr: int = (CD_DATA[hb + 8] as int) | ((CD_DATA[hb + 9] as int) << 8);
        let t2: Str.String;
        t2.append("str lba ");
        t2.appendInt(CD_LBA);
        t2.append(" sub ");
        t2.appendInt(sub);
        t2.append(" id ");
        t2.appendInt(w0);
        t2.append("/");
        t2.appendInt(w1);
        t2.append(" sec ");
        t2.appendInt(si);
        t2.append("/");
        t2.appendInt(sc);
        t2.append(" frame ");
        t2.appendInt(fr);
        t2.append(" unread ");
        if (CD_SECRDY) { t2.append("1"); } else { t2.append("0"); }
        Console.println(t2.cstr());
    }
    if (CD_STR_LOG && CD_RAW && magic == 0x0160 && hb == 12) {
        let df: int = (CD_DATA[hb + 8] as int) | ((CD_DATA[hb + 9] as int) << 8);
        if (df <= 0x12 && CD_SDUMP < 200) {
            CD_SDUMP = CD_SDUMP + 1;
            let dsn: int = (CD_DATA[hb + 4] as int) | ((CD_DATA[hb + 5] as int) << 8);
            let dnc: int = (CD_DATA[hb + 6] as int) | ((CD_DATA[hb + 7] as int) << 8);
            cdStrsLine("STRS", CD_LBA, df, dsn, dnc, cdSumData());
            if (CD_STRD_LOG) { for (let off: int = 0; off < 2016; off = off + 504) { cdStrdLine(df, dsn, off); } }
        }
    }
    if (CD_SECRDY) {
        cdRsk("CDSKIP", true);
        if (CD_PFR >= 0) { cdCodeDump(); }
        if (!CDH_DONE && CD_PFR >= 0) { CDH_DONE = true; cdHistDump(); }
        cdLostSnapshot();
        CD_LOST = CD_LOST + 1;
        if (CDL_N < 16) {
            CDL_LBA[CDL_N] = CD_PLBA;
            CDL_FR[CDL_N] = CD_PFR;
            CDL_SNO[CDL_N] = CD_PSNO;
            CDL_EV[CDL_N] = CDE_N;
        }
        CDL_N = CDL_N + 1;
    }
    if (magic == 0x0160) {
        CD_PLBA = CD_LBA;
        CD_PFR = (CD_DATA[hb + 8] as int) | ((CD_DATA[hb + 9] as int) << 8);
        CD_PSNO = (CD_DATA[hb + 4] as int) | ((CD_DATA[hb + 5] as int) << 8);
    } else {
        CD_PLBA = CD_LBA;
        CD_PFR = 0 - 1;
        CD_PSNO = 0 - 1;
    }
    CD_SECRDY = true;
    cdDeliverDbg();
    dbgLine("SECTOR lba/first word", CD_LBA as i64, (CD_DATA[0] as i64) | ((CD_DATA[1] as i64) << 8) | ((CD_DATA[2] as i64) << 16) | ((CD_DATA[3] as i64) << 24));
    CD_LBA = CD_LBA + 1;
    cdqNew(0, 1);
    cdqByte(cdStat());
}

function cdromStep(cyc: i64) => void {
    CDE_CYC = CDE_CYC + cyc;
    if (CD_READING) {
        CD_RTIMER = CD_RTIMER - cyc;
        if (CD_RTIMER <= 0) {
            let holdBlock: bool = CD_HOLD_UNREAD && CD_SECRDY && (CD_MODE & 0x20) != 0;
            if (!CD_SECRDY) { CD_HOLDCYC = 0; }
            if (holdBlock && CD_HOLDCYC > CD_HOLD_MAX) {
                holdBlock = false;
                CD_HOLDOVR = CD_HOLDOVR + 1;
                if (CD_HOLDOVR <= 20) { dbgLine("CD hold timed out, lba", CD_LBA as i64, CD_HOLDOVR as i64); Console.print("cd: hold timed out at lba "); Console.print(CD_LBA); Console.print("\n"); }
            }
            let dmaBlock: bool = DMA1PEND && (CD_MODE & 0x20) != 0 && CD_DMAHOLD < CD_DMAHOLD_MAX;
            if (dmaBlock && CDQ_N < 2 && (CD_IRQFLAG & 7) == 0 && !holdBlock) {
                if (CD_DMAHOLD == 0) { CD_DMAHOLD_N = CD_DMAHOLD_N + 1; }
                CD_DMAHOLD = CD_DMAHOLD + cyc;
            }
            if (CDQ_N < 2 && (CD_IRQFLAG & 7) == 0 && !holdBlock && !dmaBlock) {
                CD_DMAHOLD = 0;
                CD_HOLDCYC = 0;
                if ((CD_MODE & 0x80) != 0) { CD_RTIMER = CD_RTIMER + CD_SEC2X; } else { CD_RTIMER = CD_RTIMER + CD_SEC1X; }
                cdSectorDone();
            } else {
                if (holdBlock && CDQ_N < 2 && (CD_IRQFLAG & 7) == 0) { CD_HOLDCYC = CD_HOLDCYC + cyc; }
                CD_RTIMER = 0;       // previous interrupt not acknowledged yet: wait instead of piling up (a full queue drops command responses)
            }
        }
    }
    if (CDQ_N > 0) {
        CDQ_T[0] = CDQ_T[0] - cyc;
        if (CDQ_T[0] <= 0 && (CD_IRQFLAG & 7) == 0) {
            CD_RLEN = CDQ_LEN[0];
            CD_RPOS = 0;
            for (let i: int = 0; i < 16; i = i + 1) { CD_RESP[i] = CDQ_B[i]; }
            CD_IRQFLAG = CDQ_INT[0];
            cdEv(1, CD_IRQFLAG, CD_RESP[0] as int, CDQ_N);
            if (CD_TRACE) {
                let show: bool = true;
                if (CD_IRQFLAG == 1) {
                    CD_TRN = CD_TRN + 1;
                    if (CD_TRN > 30) { show = false; }
                }
                if (show) {
                    let t: Str.String;
                    t.append("cd INT");
                    t.appendInt(CD_IRQFLAG);
                    t.append(" resp:");
                    for (let i: int = 0; i < CD_RLEN; i = i + 1) {
                        t.append(" ");
                        cdHex(&t, CD_RESP[i]);
                    }
                    Console.println(t.cstr());
                }
            }
            for (let k: int = 1; k < CDQ_N; k = k + 1) {
                CDQ_T[k - 1] = CDQ_T[k];
                CDQ_INT[k - 1] = CDQ_INT[k];
                CDQ_LEN[k - 1] = CDQ_LEN[k];
                for (let i: int = 0; i < 16; i = i + 1) { CDQ_B[(k - 1) * 16 + i] = CDQ_B[k * 16 + i]; }
            }
            CDQ_N = CDQ_N - 1;
            CD_BUSY = 0;
            if ((CD_IRQFLAG & CD_IRQEN) != 0) { irqRaise(2); }
            DBG_HELD = false;
            dbgLine("DELIVER int", CD_IRQFLAG as i64, CD_RLEN as i64);
        } else if (CDQ_T[0] <= 0 && !DBG_HELD) {
            DBG_HELD = true;                             // printed once per blocked response
            dbgLine("HELD int", CDQ_INT[0] as i64, CD_IRQFLAG as i64);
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
    let rv: i64 = cdromRead0(a);
    cdIoTrace("R", a, rv);
    return rv;
}
function cdromRead0(a: i64) => i64 {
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
            let v: int = CD_FIFO[CD_DPOS];
            CD_DPOS = CD_DPOS + 1;
            return v as i64;
        }
        return 0;
    }
    if ((CD_IDX & 1) == 0) { return ((CD_REQ as i64) | 0xE0) as i64; }   // request register (bit 7 = BFRD)
    return (CD_IRQFLAG | 0xE0) as i64;                                    // IRQ flag / enable
}

function cdromWrite(a: i64, v: i64) => void {
    cdIoTrace("W", a, v);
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
            let rdy: i64 = 0;
            if (CD_SECRDY) { rdy = 1; }
            dbgLine("REQUEST value/secready", b as i64, rdy);
            if ((b & 0x80) != 0) {
                if (CD_SECRDY) {                         // a new sector arrived: latch it once
                    cdRsk("CDREAD", false);
                    CD_SECRDY = false;
                    // The sector timer is parked at 0 while the hold waits for this read. Delivering the next sector (and its INT1)
                    // the instant the game reads would raise it inside the game's own ready callback, before the game has finished
                    // with the previous interrupt (FF7 loses the last sector of a movie frame that way). Real drives never deliver
                    // two sectors closer than 1/150 s apart: leave the game time to finish.
                    if (CD_READING && CD_RTIMER <= 0) { CD_RTIMER = CD_SEC2X; }
                    if ((CD_MODE & 0x20) != 0) { CD_FIFOLEN = 2340; } else { CD_FIFOLEN = 2048; }
                    for (let i: int = 0; i < CD_FIFOLEN; i = i + 1) { CD_FIFO[i] = CD_DATA[i]; }   // the next sector must not change what the game is still reading
                    CD_DPOS = 0;                         // NEW: a fresh latch always restarts the FIFO from byte 0
                    CD_DLEN = CD_FIFOLEN;                // NEW: ...and arms the full length of the new sector
                    if (CD_STR_LOG && CD_PFR >= 0 && CD_PFR <= 0x12 && CD_FIFOLEN == 2340 && CD_FSUMN < 300) {
                        CD_FSUMN = CD_FSUMN + 1;
                        cdStrsLine("STRF", CD_PLBA, CD_PFR, CD_PSNO, 0, cdSumFifo());
                    }
                } else if ((CD_REQ & 0x80) == 0 && CD_FIFOLEN > 0) {
                    // rising edge with no fresh latch: game cleared BFRD then set it again -> re-read the latched sector
                    CD_DPOS = 0;
                    CD_DLEN = CD_FIFOLEN;
                }
                // else: BFRD was already 1 and nothing new latched -> keep the current read position (no-op)
            } else {
                CD_DPOS = 0;
                CD_DLEN = 0;
            }
            CD_REQ = b;
            cdEv(3, b, rdy as int, CD_DLEN);
        }
    } else if (CD_IDX == 1) {
        if (r == 2) {
            CD_IRQEN = b & 0x1F;
            cdEv(7, b, CD_IRQFLAG, 0);
            dbgLine("IRQEN write", b as i64, 0);
            if ((CD_IRQFLAG & CD_IRQEN) != 0) { irqRaise(2); }
        } else if (r == 3) {
            let before: int = CD_IRQFLAG;
            CD_IRQFLAG = CD_IRQFLAG & ((b & 31) ^ 31);   // acknowledge
            cdEv(2, b, before, 0);
            dbgLine("ACK value/before", b as i64, before as i64);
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
        if (idx < CD_DLEN) { w = w | ((CD_FIFO[idx] as i64) << (k * 8)); }
    }
    CD_DPOS = CD_DPOS + 4;
    if (CD_DPOS > CD_DLEN) { CD_DPOS = CD_DLEN; }
    return w;
}
