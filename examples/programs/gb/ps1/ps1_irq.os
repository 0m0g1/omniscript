// ps1/ps1_irq.os  interrupt controller (I_STAT / I_MASK)
// IRQ lines: 0 VBLANK, 1 GPU, 2 CDROM, 3 DMA, 4 TMR0, 5 TMR1, 6 TMR2, 7 SIO0 (pad / memory card), 8 SIO1, 9 SPU, 10 lightpen
let ISTAT: i64 = 0;
let IMASK: i64 = 0;

// Debug: count raises that hit a line whose I_STAT bit is still set (the edge is coalesced, i.e. an IRQ is lost).
// irqCoalesced[n] is per line; irqCdCoalesced mirrors line 2 (CDROM) for easy dumping.
let irqCoalesced: i64 = 0;
let irqCdCoalesced: i64 = 0;
let irqCdRaises: i64 = 0;
let IRQ_RAISED: i64[11];   // debug: raises per line (0..10)

function irqRaise(n: int) => void {
    let bit: i64 = 1;
    let m: i64 = bit << n;
    IRQ_RAISED[n] = IRQ_RAISED[n] + 1;
    if (n == 2) { irqCdRaises = irqCdRaises + 1; }
    if ((ISTAT & m) != 0) {
        irqCoalesced = irqCoalesced + 1;
        if (n == 2) { irqCdCoalesced = irqCdCoalesced + 1; }
    }
    ISTAT = ISTAT | m;
}

// The CPU sees COP0 Cause bit 10 = (I_STAT & I_MASK) != 0.
function irqActive() => bool {
    return (ISTAT & IMASK) != 0;
}
