// avr_speed_test.os: how fast can Omniscript run an AVR-style interpreter loop?
// Not a full AVR core. It has the parts that decide speed: 16-bit fetch, decode, register file in memory,
// SREG flag maths, loads/stores, branches with 1/2 cycle timing, and an optional timer + interrupt check per instruction.
// Two dispatch styles are compared: nested switch on the top nibble, and a 65536-entry opcode -> id table.
// Reports: millions of AVR cycles per second, and the factor over a real 16 MHz Arduino Uno (>= 1.0 means real time).
//
//   & $os avr_speed_test.os                (run it the way you normally run programs; if there is an
//                                          optimized / AOT mode, run that too and send both outputs)
module Time = import "standard/1/Time.os";
module Console = import "standard/1/Console.os";
module Io = import "standard/1/c/console.os";

let FLASH: u16[32768];     // 32K words = 64 KB, more than an ATmega328P needs
let DATA: u8[2304];        // r0-r31 at 0x00, I/O at 0x20, SRAM from 0x100 (2 KB), like the real chip
let OPID: u8[65536];       // opcode -> handler id

// handler ids
const ID_UNKNOWN: int = 0;
const ID_NOP: int = 1;
const ID_ADD: int = 2;
const ID_ADC: int = 3;
const ID_MOV: int = 4;
const ID_EOR: int = 5;
const ID_INC: int = 6;
const ID_DEC: int = 7;
const ID_OUT: int = 8;
const ID_IN: int = 9;
const ID_STXP: int = 10;
const ID_LDXP: int = 11;
const ID_CPI: int = 12;
const ID_SUBI: int = 13;
const ID_BRNE: int = 14;
const ID_RJMP: int = 15;
const ID_LDI: int = 16;

function classify(op: int) => int {
    if (op == 0x0000) { return ID_NOP; }
    if ((op & 0xFC00) == 0x0C00) { return ID_ADD; }
    if ((op & 0xFC00) == 0x1C00) { return ID_ADC; }
    if ((op & 0xFC00) == 0x2C00) { return ID_MOV; }
    if ((op & 0xFC00) == 0x2400) { return ID_EOR; }
    if ((op & 0xFE0F) == 0x9403) { return ID_INC; }
    if ((op & 0xFE0F) == 0x940A) { return ID_DEC; }
    if ((op & 0xF800) == 0xB800) { return ID_OUT; }
    if ((op & 0xF800) == 0xB000) { return ID_IN; }
    if ((op & 0xFE0F) == 0x920D) { return ID_STXP; }
    if ((op & 0xFE0F) == 0x900D) { return ID_LDXP; }
    if ((op & 0xF000) == 0x3000) { return ID_CPI; }
    if ((op & 0xF000) == 0x5000) { return ID_SUBI; }
    if ((op & 0xFC07) == 0xF401) { return ID_BRNE; }
    if ((op & 0xF000) == 0xC000) { return ID_RJMP; }
    if ((op & 0xF000) == 0xE000) { return ID_LDI; }
    return ID_UNKNOWN;
}

function buildTable() => void {
    for (let i: int = 0; i < 65536; i = i + 1) { OPID[i] = classify(i) as u8; }
}

struct Avr {
    pc: int = 0;
    sreg: int = 0;
    cycles: i64 = 0;
    insns: i64 = 0;
    tcnt: int = 0;          // stand-in for timer 0
    tifr: int = 0;

    reset() => void {
        for (let i: int = 0; i < 2304; i = i + 1) { DATA[i] = 0 as u8; }
        this.pc = 0;
        this.sreg = 0;
        this.cycles = 0;
        this.insns = 0;
        this.tcnt = 0;
        this.tifr = 0;
    }

    // ---- flag maths shared by both dispatchers
    doAdd(d: int, r: int, c: int) => void {
        let a: int = DATA[d];
        let b: int = DATA[r];
        let sum: int = a + b + c;
        let res: int = sum & 0xFF;
        let s: int = this.sreg & 0xC0;                       // keep I and T
        if (sum > 255) { s = s | 1; }                        // C
        if (res == 0) { s = s | 2; }                         // Z
        if ((res & 0x80) != 0) { s = s | 4; }                // N
        let v: int = (a ^ res) & (b ^ res) & 0x80;
        if (v != 0) { s = s | 8; }                           // V
        if ((((res >> 7) & 1) ^ ((v >> 7) & 1)) != 0) { s = s | 16; }   // S = N xor V
        if (((a & 0xF) + (b & 0xF) + c) > 0xF) { s = s | 32; }           // H
        this.sreg = s;
        DATA[d] = res as u8;
    }

    // store = true for SUBI, false for CPI
    doSub(d: int, k: int, store: bool) => void {
        let a: int = DATA[d];
        let res: int = (a - k) & 0xFF;
        let na: int = 0xFF ^ a;
        let nk: int = 0xFF ^ k;
        let h: int = (na & k) | (k & res) | (res & na);
        let vb: int = (a & nk & (0xFF ^ res)) | (na & k & res);
        let s: int = this.sreg & 0xC0;
        if ((h & 0x80) != 0) { s = s | 1; }                  // C
        if (res == 0) { s = s | 2; }                         // Z
        if ((res & 0x80) != 0) { s = s | 4; }                // N
        if ((vb & 0x80) != 0) { s = s | 8; }                 // V
        if ((((res >> 7) & 1) ^ ((vb >> 7) & 1)) != 0) { s = s | 16; }   // S
        if ((h & 0x08) != 0) { s = s | 32; }                 // H
        this.sreg = s;
        if (store) { DATA[d] = res as u8; }
    }

    doIncDec(d: int, delta: int) => void {
        let a: int = DATA[d];
        let res: int = (a + delta) & 0xFF;
        let s: int = this.sreg & 0xE1;                       // keep I T H and C
        if (res == 0) { s = s | 2; }
        if ((res & 0x80) != 0) { s = s | 4; }
        let v: int = 0;
        if (delta == 1 && a == 0x7F) { v = 1; }
        if (delta != 1 && a == 0x80) { v = 1; }
        if (v != 0) { s = s | 8; }
        if ((((res >> 7) & 1) ^ v) != 0) { s = s | 16; }
        this.sreg = s;
        DATA[d] = res as u8;
    }

    stXp(r: int) => void {
        let x: int = DATA[26] | (DATA[27] << 8);
        if (x < 2304) { DATA[x] = DATA[r]; }
        x = x + 1;
        DATA[26] = (x & 0xFF) as u8;
        DATA[27] = ((x >> 8) & 0xFF) as u8;
    }

    ldXp(d: int) => void {
        let x: int = DATA[26] | (DATA[27] << 8);
        if (x < 2304) { DATA[d] = DATA[x]; }
        x = x + 1;
        DATA[26] = (x & 0xFF) as u8;
        DATA[27] = ((x >> 8) & 0xFF) as u8;
    }

    // ---- dispatch style 1: nested switch on the top nibble
    step1() => int {
        let op: int = FLASH[this.pc];
        this.pc = this.pc + 1;
        let hi: int = op >> 12;
        switch (hi) {
            case 0: {
                if ((op & 0xFC00) == 0x0C00) { this.doAdd((op >> 4) & 0x1F, ((op >> 5) & 0x10) | (op & 0x0F), 0); }
                return 1;
            }
            case 1: {
                if ((op & 0xFC00) == 0x1C00) { this.doAdd((op >> 4) & 0x1F, ((op >> 5) & 0x10) | (op & 0x0F), this.sreg & 1); }
                return 1;
            }
            case 2: {
                let d: int = (op >> 4) & 0x1F;
                let r: int = ((op >> 5) & 0x10) | (op & 0x0F);
                if ((op & 0xFC00) == 0x2C00) { DATA[d] = DATA[r]; }
                else if ((op & 0xFC00) == 0x2400) {
                    let res: int = DATA[d] ^ DATA[r];
                    let s: int = this.sreg & 0xE1;
                    if (res == 0) { s = s | 2; }
                    if ((res & 0x80) != 0) { s = s | 20; }   // N and S (V is 0)
                    this.sreg = s;
                    DATA[d] = res as u8;
                }
                return 1;
            }
            case 3: {
                this.doSub(16 + ((op >> 4) & 0xF), ((op >> 4) & 0xF0) | (op & 0xF), false);
                return 1;
            }
            case 5: {
                this.doSub(16 + ((op >> 4) & 0xF), ((op >> 4) & 0xF0) | (op & 0xF), true);
                return 1;
            }
            case 9: {
                let r: int = (op >> 4) & 0x1F;
                if ((op & 0xFE0F) == 0x920D) { this.stXp(r); return 2; }
                if ((op & 0xFE0F) == 0x900D) { this.ldXp(r); return 2; }
                if ((op & 0xFE0F) == 0x9403) { this.doIncDec(r, 1); return 1; }
                if ((op & 0xFE0F) == 0x940A) { this.doIncDec(r, 255); return 1; }
                return 1;
            }
            case 0xB: {
                let a: int = ((op >> 5) & 0x30) | (op & 0x0F);
                let r: int = (op >> 4) & 0x1F;
                if ((op & 0x0800) != 0) { DATA[0x20 + a] = DATA[r]; } else { DATA[r] = DATA[0x20 + a]; }
                return 1;
            }
            case 0xC: {
                let k: int = op & 0xFFF;
                if (k >= 2048) { k = k - 4096; }
                this.pc = this.pc + k;
                return 2;
            }
            case 0xE: {
                DATA[16 + ((op >> 4) & 0xF)] = (((op >> 4) & 0xF0) | (op & 0xF)) as u8;
                return 1;
            }
            case 0xF: {
                if ((op & 0xFC07) == 0xF401) {
                    if ((this.sreg & 2) == 0) {
                        let k: int = (op >> 3) & 0x7F;
                        if (k >= 64) { k = k - 128; }
                        this.pc = this.pc + k;
                        return 2;
                    }
                }
                return 1;
            }
            default: {
                return 1;
            }
        }
        return 1;
    }

    // ---- dispatch style 2: opcode -> id table, then one flat switch
    step2() => int {
        let op: int = FLASH[this.pc];
        this.pc = this.pc + 1;
        let id: int = OPID[op];
        switch (id) {
            case 2: { this.doAdd((op >> 4) & 0x1F, ((op >> 5) & 0x10) | (op & 0x0F), 0); return 1; }
            case 3: { this.doAdd((op >> 4) & 0x1F, ((op >> 5) & 0x10) | (op & 0x0F), this.sreg & 1); return 1; }
            case 4: { DATA[(op >> 4) & 0x1F] = DATA[((op >> 5) & 0x10) | (op & 0x0F)]; return 1; }
            case 5: {
                let d: int = (op >> 4) & 0x1F;
                let res: int = DATA[d] ^ DATA[((op >> 5) & 0x10) | (op & 0x0F)];
                let s: int = this.sreg & 0xE1;
                if (res == 0) { s = s | 2; }
                if ((res & 0x80) != 0) { s = s | 20; }
                this.sreg = s;
                DATA[d] = res as u8;
                return 1;
            }
            case 6: { this.doIncDec((op >> 4) & 0x1F, 1); return 1; }
            case 7: { this.doIncDec((op >> 4) & 0x1F, 255); return 1; }
            case 8: { DATA[0x20 + (((op >> 5) & 0x30) | (op & 0x0F))] = DATA[(op >> 4) & 0x1F]; return 1; }
            case 9: { DATA[(op >> 4) & 0x1F] = DATA[0x20 + (((op >> 5) & 0x30) | (op & 0x0F))]; return 1; }
            case 10: { this.stXp((op >> 4) & 0x1F); return 2; }
            case 11: { this.ldXp((op >> 4) & 0x1F); return 2; }
            case 12: { this.doSub(16 + ((op >> 4) & 0xF), ((op >> 4) & 0xF0) | (op & 0xF), false); return 1; }
            case 13: { this.doSub(16 + ((op >> 4) & 0xF), ((op >> 4) & 0xF0) | (op & 0xF), true); return 1; }
            case 14: {
                if ((this.sreg & 2) == 0) {
                    let k: int = (op >> 3) & 0x7F;
                    if (k >= 64) { k = k - 128; }
                    this.pc = this.pc + k;
                    return 2;
                }
                return 1;
            }
            case 15: {
                let k: int = op & 0xFFF;
                if (k >= 2048) { k = k - 4096; }
                this.pc = this.pc + k;
                return 2;
            }
            case 16: { DATA[16 + ((op >> 4) & 0xF)] = (((op >> 4) & 0xF0) | (op & 0xF)) as u8; return 1; }
            default: { return 1; }
        }
        return 1;
    }

    // ---- peripherals stub: one 8-bit timer and the interrupt check every instruction (real cores do more, so this is optimistic)
    tick(c: int) => void {
        this.tcnt = this.tcnt + c;
        if (this.tcnt >= 256) { this.tcnt = this.tcnt - 256; this.tifr = 1; }
    }
    irqPending() => bool {
        return (this.sreg & 0x80) != 0 && this.tifr != 0;   // the I flag is never set in this benchmark
    }

    // ---- run loops (until the cycle count reaches target)
    run1(target: i64) => void {
        while (this.cycles < target) {
            this.cycles = this.cycles + this.step1();
            this.insns = this.insns + 1;
        }
    }
    run1p(target: i64) => void {
        while (this.cycles < target) {
            let c: int = this.step1();
            this.cycles = this.cycles + c;
            this.insns = this.insns + 1;
            this.tick(c);
            if (this.irqPending()) { this.pc = 0x10; this.tifr = 0; }
        }
    }
    run2(target: i64) => void {
        while (this.cycles < target) {
            this.cycles = this.cycles + this.step2();
            this.insns = this.insns + 1;
        }
    }
    run2p(target: i64) => void {
        while (this.cycles < target) {
            let c: int = this.step2();
            this.cycles = this.cycles + c;
            this.insns = this.insns + 1;
            this.tick(c);
            if (this.irqPending()) { this.pc = 0x10; this.tifr = 0; }
        }
    }

    hash() => i64 {
        let h: i64 = 7;
        for (let i: int = 0; i < 32; i = i + 1) { h = (h * 31 + (DATA[i] as i64)) & 0x7FFFFFFF; }
        for (let i: int = 0x100; i < 0x200; i = i + 1) { h = (h * 31 + (DATA[i] as i64)) & 0x7FFFFFFF; }
        h = (h * 31 + (this.sreg as i64)) & 0x7FFFFFFF;
        h = (h * 31 + (this.pc as i64)) & 0x7FFFFFFF;
        h = (h * 31 + this.cycles) & 0x7FFFFFFF;
        return h;
    }
}

// ---- tiny assembler for the test program
function encLdi(d: int, k: int) => int { return 0xE000 | ((k & 0xF0) << 4) | ((d - 16) << 4) | (k & 0x0F); }
function encRR(base: int, d: int, r: int) => int { return base | ((r & 0x10) << 5) | (d << 4) | (r & 0x0F); }
function encCpi(d: int, k: int) => int { return 0x3000 | ((k & 0xF0) << 4) | ((d - 16) << 4) | (k & 0x0F); }
function encOut(a: int, r: int) => int { return 0xB800 | ((a & 0x30) << 5) | (r << 4) | (a & 0x0F); }
function encStXp(r: int) => int { return 0x920D | (r << 4); }
function encInc(d: int) => int { return 0x9403 | (d << 4); }
function encBrne(k: int) => int { return 0xF401 | ((k & 0x7F) << 3); }
function encRjmp(k: int) => int { return 0xC000 | (k & 0xFFF); }

// A loop that looks like typical firmware: ALU ops with flags, a store, an I/O write, a counter, a branch.
//   5: add r16,r17  6: adc r18,r1  7: mov r19,r16  8: eor r19,r18  9: inc r20  10: out PORTB,r20
//  11: st X+,r19   12: cpi r26,0xF0  13: brne 5   14: ldi r26,0   15: rjmp 5
function loadProgram() => void {
    for (let i: int = 0; i < 32768; i = i + 1) { FLASH[i] = 0 as u16; }
    FLASH[0] = encLdi(16, 0) as u16;
    FLASH[1] = encLdi(17, 1) as u16;
    FLASH[2] = encLdi(18, 0) as u16;
    FLASH[3] = encLdi(26, 0) as u16;
    FLASH[4] = encLdi(27, 1) as u16;                  // X = 0x0100
    FLASH[5] = encRR(0x0C00, 16, 17) as u16;
    FLASH[6] = encRR(0x1C00, 18, 1) as u16;
    FLASH[7] = encRR(0x2C00, 19, 16) as u16;
    FLASH[8] = encRR(0x2400, 19, 18) as u16;
    FLASH[9] = encInc(20) as u16;
    FLASH[10] = encOut(5, 20) as u16;
    FLASH[11] = encStXp(19) as u16;
    FLASH[12] = encCpi(26, 0xF0) as u16;
    FLASH[13] = encBrne(5 - 14) as u16;
    FLASH[14] = encLdi(26, 0) as u16;
    FLASH[15] = encRjmp(5 - 16) as u16;
}

function nowNs() => i64 { return Time.monotonicNs() as i64; }

function line(text: char*) => void { Console.println(text); }

// mode: 0 nested, 1 nested + peripherals, 2 table, 3 table + peripherals. Runs for about 2 seconds.
function measure(mode: int, name: char*) => void {
    let c: Avr;
    c.reset();
    loadProgram();
    let t0: i64 = nowNs();
    let el: i64 = 0;
    while (el < 2000000000) {
        let target: i64 = c.cycles + 1000000;
        if (mode == 0) { c.run1(target); }
        else if (mode == 1) { c.run1p(target); }
        else if (mode == 2) { c.run2(target); }
        else { c.run2p(target); }
        el = nowNs() - t0;
    }
    let mc: double = ((c.cycles as double) / (el as double)) * 1000.0;     // million cycles per second
    let mi: double = ((c.insns as double) / (el as double)) * 1000.0;      // million instructions per second
    let buf: [200]char;
    Io.snprintf(&buf as char*, 200, "%-34s %8.1f Mcycles/s  %8.1f Minsn/s  %6.2fx real time (16 MHz)", name, mc, mi, mc / 16.0);
    line(&buf as char*);
}

// same program, same cycle budget: all four runners must end in the same state
function checkAgree() => bool {
    let a: Avr; a.reset(); loadProgram(); a.run1(300000);
    let b: Avr; b.reset(); loadProgram(); b.run1p(300000);
    let c: Avr; c.reset(); loadProgram(); c.run2(300000);
    let d: Avr; d.reset(); loadProgram(); d.run2p(300000);
    let ha: i64 = a.hash();
    let hb: i64 = b.hash();
    let hc: i64 = c.hash();
    let hd: i64 = d.hash();
    let buf: [200]char;
    Io.snprintf(&buf as char*, 200, "state hashes: %lld %lld %lld %lld", ha, hb, hc, hd);
    line(&buf as char*);
    return ha == hb && hb == hc && hc == hd;
}

// context: plain integer loop speed, so the interpreter numbers can be judged against the language's raw speed
function baseline() => void {
    let x: i64 = 1;
    let n: i64 = 0;
    let t0: i64 = nowNs();
    let el: i64 = 0;
    while (el < 1000000000) {
        for (let i: int = 0; i < 10000000; i = i + 1) { x = (x * 1103515245 + 12345) & 0x7FFFFFFF; }
        n = n + 10000000;
        el = nowNs() - t0;
    }
    let buf: [200]char;
    Io.snprintf(&buf as char*, 200, "baseline integer loop: %.1f M iterations/s (checksum %lld)", ((n as double) / (el as double)) * 1000.0, x);
    line(&buf as char*);
}

function main() => int {
    line("AVR-style interpreter speed test (about 2 s per line)");
    buildTable();
    if (!checkAgree()) {
        line("FAIL: the dispatch variants disagree, so the speed numbers cannot be trusted.");
        return 1;
    }
    line("PASS: all four variants end in the same state.");
    baseline();
    measure(0, "nested switch");
    measure(1, "nested switch + timer + irq check");
    measure(2, "opcode table + switch");
    measure(3, "opcode table + timer + irq check");
    line("Send me this whole output, plus how you ran it (JIT or AOT, any flags).");
    return 0;
}
