// n64/n64_tlb.os  Address translation + the 32 entry TLB.
// kseg0 / kseg1 (0x80000000..0xBFFFFFFF) are a fixed window onto physical memory. kuseg / ksseg / kseg3 go through the TLB (Zelda OoT/MM and others use it).
// n64Translate returns the physical address, or -1 after setting N64_FAULT: cpuStep (n64_cpu.os) then raises the TLB exception.
// Entry fields: TLB_MASK = PageMask (0 = 4 KB pages, 0x6000 = 16 KB, ... 0x1FFFE000 = 16 MB), TLB_HI = VPN2 | G (bit 12) | ASID (bits 0-7),
// TLB_LO0 / TLB_LO1 = PFN << 6 | C << 3 | D (bit 2) | V (bit 1) | G (bit 0).

const N64_K0: i64 = 2147483648;              // 0x80000000
const N64_K2: i64 = 3221225472;              // 0xC0000000
const N64_VPNMASK: i64 = 4294959104;         // 0xFFFFE000

let TLB_MASK: i64[32];
let TLB_HI: i64[32];
let TLB_LO0: i64[32];
let TLB_LO1: i64[32];

function tlbLookup(a: i64, write: bool) => i64 {
    let asid: i64 = N64_C0[C0_ENTRYHI] & 255;
    for (let i: int = 0; i < 32; i = i + 1) {
        let m: i64 = TLB_MASK[i];
        let hi: i64 = TLB_HI[i];
        if (((a ^ hi) & N64_VPNMASK & (~m)) == 0 && ((hi & 4096) != 0 || (hi & 255) == asid)) {
            let off: i64 = (m >> 1) | 4095;                 // offset bits inside one page
            let lo: i64 = TLB_LO0[i];
            if ((a & (off + 1)) != 0) { lo = TLB_LO1[i]; }  // odd page of the pair
            if ((lo & 2) == 0) {                            // invalid
                N64_FAULT = 2; if (write) { N64_FAULT = 3; }
                N64_FAULTVA = a; N64_FAULTREFILL = false;
                return -1;
            }
            if (write && (lo & 4) == 0) {                   // clean page: TLB modified exception
                N64_FAULT = 1; N64_FAULTVA = a; N64_FAULTREFILL = false;
                return -1;
            }
            let pfn: i64 = (lo >> 6) & 1048575;
            return ((pfn << 12) & (~off)) | (a & off);
        }
    }
    N64_FAULT = 2; if (write) { N64_FAULT = 3; }
    N64_FAULTVA = a; N64_FAULTREFILL = true;               // no entry: refill handler
    return -1;
}

function n64Translate(v: i64, write: bool) => i64 {
    let a: i64 = v & N64_M32;
    if (a >= N64_K0 && a < N64_K2) { return a & 536870911; }      // & 0x1FFFFFFF
    return tlbLookup(a, write);
}

function tlbWriteEntry(i: int) => void {
    let m: i64 = N64_C0[C0_PAGEMASK] & 536862720;           // 0x1FFFE000
    let lo0: i64 = N64_C0[C0_ENTRYLO0] & 67108863;
    let lo1: i64 = N64_C0[C0_ENTRYLO1] & 67108863;
    let g: i64 = lo0 & lo1 & 1;
    TLB_MASK[i] = m;
    TLB_HI[i] = (N64_C0[C0_ENTRYHI] & N64_VPNMASK & (~m)) | (N64_C0[C0_ENTRYHI] & 255) | (g << 12);
    TLB_LO0[i] = (lo0 & (~1)) | g;
    TLB_LO1[i] = (lo1 & (~1)) | g;
}

function tlbRead() => void {
    let i: int = (N64_C0[C0_INDEX] & 31) as int;
    N64_C0[C0_PAGEMASK] = TLB_MASK[i];
    N64_C0[C0_ENTRYHI] = n64Sx32(TLB_HI[i] & (~4096));
    N64_C0[C0_ENTRYLO0] = TLB_LO0[i];
    N64_C0[C0_ENTRYLO1] = TLB_LO1[i];
}

function tlbWriteIndexed() => void { tlbWriteEntry((N64_C0[C0_INDEX] & 31) as int); }

function tlbWriteRandom() => void {
    let r: int = (N64_C0[C0_RANDOM] & 31) as int;
    tlbWriteEntry(r);
    let w: int = (N64_C0[C0_WIRED] & 31) as int;
    r = r - 1;
    if (r < w) { r = 31; }
    N64_C0[C0_RANDOM] = r as i64;
}

function tlbProbe() => void {
    let eh: i64 = N64_C0[C0_ENTRYHI];
    let found: int = -1;
    for (let i: int = 0; i < 32; i = i + 1) {
        let hi: i64 = TLB_HI[i];
        if (found < 0 && ((eh ^ hi) & N64_VPNMASK & (~TLB_MASK[i])) == 0 && ((hi & 4096) != 0 || (hi & 255) == (eh & 255))) { found = i; }
    }
    if (found >= 0) { N64_C0[C0_INDEX] = found as i64; } else { N64_C0[C0_INDEX] = 2147483648; }
}
