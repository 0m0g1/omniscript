// ps1/ps1_irq.os  interrupt controller (I_STAT / I_MASK)
// IRQ lines: 0 VBLANK, 1 GPU, 2 CDROM, 3 DMA, 4 TMR0, 5 TMR1, 6 TMR2, 7 SIO0 (pad / memory card), 8 SIO1, 9 SPU, 10 lightpen
let ISTAT: i64 = 0;
let IMASK: i64 = 0;

function irqRaise(n: int) => void {
    let bit: i64 = 1;
    ISTAT = ISTAT | (bit << n);
}

// The CPU sees COP0 Cause bit 10 = (I_STAT & I_MASK) != 0.
function irqActive() => bool {
    return (ISTAT & IMASK) != 0;
}
