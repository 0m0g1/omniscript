// n64/n64_rsp.os  RSP registers (base 0x04040000) + HLE task runner. No RSP code is executed.
// Regs: 00 MEM_ADDR | 04 DRAM_ADDR | 08 RD_LEN (DRAM->RSP) | 0C WR_LEN (RSP->DRAM) | 10 STATUS | 14 DMA_FULL | 18 DMA_BUSY | 1C SEMAPHORE | 0x40000 PC
// STATUS bits: 0 halted, 1 broke, 2 dma busy, 3 dma full, 4 io busy, 5 single step, 6 interrupt on break, 7..14 signals 0..7
//   libultra names: sig0 (bit 7) = YIELD request, sig1 (bit 8) = YIELDED, sig2 (bit 9) = TASKDONE.
// How a task starts: libultra writes an OSTask (64 bytes) into DMEM 0xFC0 via RSP DMA, then clears the halt bit (STATUS write bit 0).
// We catch that moment (rspRun) and finish the whole task immediately, then halt + break and raise the SP interrupt.
//
// SESSION 3 FIX: a finished task must also set sig2 (TASKDONE, status bit 9) like the real microcode does before its break.
// libultra's __osException SP handler tests SP_STATUS & (YIELDED | TASKDONE): if neither is set it posts OS_EVENT_SP_BREAK
// instead of OS_EVENT_SP, so the scheduler never hears that the task finished and every thread waiting on it blocks forever.
// Graphics tasks also end with an RDP full sync, which raises the DP interrupt; the scheduler waits for that too (RSP_DP_ON_GFX).

let SP_MEMADDR: i64 = 0;
let SP_DRAMADDR: i64 = 0;
let SP_RDLEN: i64 = 0;
let SP_WRLEN: i64 = 0;
let SP_STATUS: i64 = 1;                      // starts halted
let SP_SEMA: i64 = 0;
let SP_PCREG: i64 = 0;
let RSP_NGFX: int = 0;                       // task counters for n64Diag (n64_main.os)
let RSP_NAUD: int = 0;
let RSP_NOTH: int = 0;
let RSP_DP_ON_GFX: bool = true;              // raise MI_DP after every gfx task (harmless if gfx_hle also raises it on FULLSYNC: the bit just stays set)
let RSP_TASKLOG: int = 0;                    // first few tasks are printed in full (OSTask dump)

function rspDumpTask() => void {
    if (!N64_DEBUG || RSP_TASKLOG >= 6) { return; }
    RSP_TASKLOG = RSP_TASKLOG + 1;
    let t: Str.String;
    t.append("RSPTASK type/flags/boot/bootsz/ucode/ucsz/udata/udsz/dram_stack/dssz/outbuf/outsz/data/datasz/yield/yieldsz:");
    for (let i: int = 0; i < 16; i = i + 1) {
        t.append(" ");
        n64Hex(&t, n64Be32(N64_DMEM, 4032 + i * 4), 8);
    }
    t.append(" status=");
    n64Hex(&t, SP_STATUS, 4);
    Console.println(t.cstr());
}

function spDma(toDram: bool, v: i64) => void {
    let len: int = ((v & 4095) + 1) as int;
    let count: int = (((v >> 12) & 255) + 1) as int;
    let skip: int = ((v >> 20) & 4095) as int;
    let mem: int = (SP_MEMADDR & 4095) as int;
    let imem: bool = (SP_MEMADDR & 4096) != 0;
    let dram: int = (SP_DRAMADDR & 16777215) as int;
    for (let r: int = 0; r < count; r = r + 1) {
        for (let i: int = 0; i < len; i = i + 1) {
            let m: int = (mem + i) & 4095;
            let d: int = dram + i;
            if (d >= 0 && d < N64_RDRAM_SIZE) {
                if (toDram) {
                    if (imem) { N64_RDRAM[d] = N64_IMEM[m]; } else { N64_RDRAM[d] = N64_DMEM[m]; }
                } else {
                    if (imem) { N64_IMEM[m] = N64_RDRAM[d]; } else { N64_DMEM[m] = N64_RDRAM[d]; }
                }
            }
        }
        mem = (mem + len) & 4095;
        dram = dram + len + skip;
    }
}

let N64_SKIPGFX: bool = false;       // set by the host (n64SetSkipGfx) when the sound queue runs low
let RSP_LASTSKIP: bool = false;
let RSP_NSKIP: int = 0;

// Called when the CPU clears the halt bit. Runs the OSTask found at DMEM 0xFC0.
function rspRun() => void {
    rspDumpTask();
    let ttype: i64 = n64Be32(N64_DMEM, 4032);          // 0xFC0 type: 1 = graphics, 2 = audio (libultra M_GFXTASK = 1, M_AUDTASK = 2)
    let ucodeData: i64 = n64Be32(N64_DMEM, 4032 + 0x18) & 536870911;
    let dataPtr: i64 = n64Be32(N64_DMEM, 4032 + 0x30) & 536870911;
    let dataSize: i64 = n64Be32(N64_DMEM, 4032 + 0x34);
    if (ttype == 1) { RSP_NGFX = RSP_NGFX + 1; } else if (ttype == 2) { RSP_NAUD = RSP_NAUD + 1; } else { RSP_NOTH = RSP_NOTH + 1; }
    if (ttype == 1) {
        if (N64_SKIPGFX && !RSP_LASTSKIP) {
            RSP_LASTSKIP = true;                        // frame skip: finish this graphics task without drawing, never two in a row
            RSP_NSKIP = RSP_NSKIP + 1;
        } else {
            RSP_LASTSKIP = false;
            gfxDetect(ucodeData);
            gfxRun(dataPtr);
        }
    } else if (ttype == 2) {
        audioRun(dataPtr, dataSize as int);
    } else {
        // Unknown task (not gfx / audio): do not stop. Finish it instantly so the game keeps running.
        let t: Str.String;
        t.append("RSP task type ");
        n64Hex(&t, ttype, 8);
        t.append(" skipped (finished as TASKDONE) (n64/n64_rsp.os rspRun)");
        n64Note(6, t.cstr());
    }
    SP_STATUS = SP_STATUS & (~256);                     // not yielded (we always run to the end)
    SP_STATUS = SP_STATUS | 512;                        // sig2 = TASKDONE (what the microcode sets before its break)
    SP_STATUS = SP_STATUS | 3;                          // halted + broke
    if ((SP_STATUS & 64) != 0) { miRaise(MI_SP); }      // interrupt on break
    if (ttype == 1 && RSP_DP_ON_GFX) { miRaise(MI_DP); }  // RDP full sync done
}

function spStatusWrite(v: i64) => void {
    if ((v & 2) != 0) { SP_STATUS = SP_STATUS | 1; }
    if ((v & 4) != 0) { SP_STATUS = SP_STATUS & (~2); }
    if ((v & 8) != 0) { miClear(MI_SP); }
    if ((v & 16) != 0) { miRaise(MI_SP); }
    if ((v & 32) != 0) { SP_STATUS = SP_STATUS & (~32); }
    if ((v & 64) != 0) { SP_STATUS = SP_STATUS | 32; }
    if ((v & 128) != 0) { SP_STATUS = SP_STATUS & (~64); }
    if ((v & 256) != 0) { SP_STATUS = SP_STATUS | 64; }
    for (let k: int = 0; k < 8; k = k + 1) {
        if ((v & (1 << (9 + k * 2))) != 0) { SP_STATUS = SP_STATUS & (~(1 << (7 + k))); }
        if ((v & (1 << (10 + k * 2))) != 0) { SP_STATUS = SP_STATUS | (1 << (7 + k)); }
    }
    if ((v & 1) != 0) {
        let wasHalted: bool = (SP_STATUS & 1) != 0;
        SP_STATUS = SP_STATUS & (~1);
        if (wasHalted) { rspRun(); }
    }
}

function spRead(off: int) => i64 {
    if (off == 0) { return SP_MEMADDR; }
    if (off == 4) { return SP_DRAMADDR; }
    if (off == 8) { return SP_RDLEN; }
    if (off == 12) { return SP_WRLEN; }
    if (off == 16) { return SP_STATUS; }
    if (off == 20) { return 0; }                         // DMA_FULL
    if (off == 24) { return 0; }                         // DMA_BUSY
    if (off == 28) { let old: i64 = SP_SEMA; SP_SEMA = 1; return old; }
    if (off == 262144) { return SP_PCREG; }              // 0x40000
    return 0;
}

function spWrite(off: int, v: i64) => void {
    if (off == 0) { SP_MEMADDR = v & 8191; }
    else if (off == 4) { SP_DRAMADDR = v & 16777215; }
    else if (off == 8) { SP_RDLEN = v; spDma(false, v); }
    else if (off == 12) { SP_WRLEN = v; spDma(true, v); }
    else if (off == 16) { spStatusWrite(v); }
    else if (off == 28) { SP_SEMA = 0; }
    else if (off == 262144) { SP_PCREG = v & 4092; }
}
