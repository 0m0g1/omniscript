// ps1/ps1_pad.os  SIO0: digital pad on port 1, no memory card.
// Registers: 0x1F801040 data, 0x1F801044 stat, 0x1F801048 mode, 0x1F80104A ctrl, 0x1F80104E baud.
// Pad exchange (one byte per write to DATA):  01 -> FF | 42 -> 41 | 00 -> 5A | 00 -> buttons lo | 00 -> buttons hi
// Every byte except the last raises an ACK (stat bit 9 + IRQ7 if ctrl bit 12) after a short delay (padStep).

let PAD_BTN: i64 = 0xFFFF;       // bit n = 0 means pressed
let SIO_STAT: i64 = 5;           // bit0 TX ready, bit2 TX idle, bit1 RX not empty, bit7 DSR, bit9 IRQ
let SIO_MODE: i64 = 0;
let SIO_CTRL: i64 = 0;
let SIO_BAUD: i64 = 0;
let PAD_IDX: int = 0;
let PAD_RXV: i64 = 255;
let PAD_ACKT: i64 = 0;

function padReset() => void {
    PAD_BTN = 0xFFFF;
    SIO_STAT = 5;
    SIO_MODE = 0;
    SIO_CTRL = 0;
    SIO_BAUD = 0;
    PAD_IDX = 0;
    PAD_RXV = 255;
    PAD_ACKT = 0;
}

// 0 select, 1 L3, 2 R3, 3 start, 4 up, 5 right, 6 down, 7 left, 8 L2, 9 R2, 10 L1, 11 R1, 12 triangle, 13 circle, 14 cross, 15 square
function padSetButton(b: int, pressed: bool) => void {
    let one: i64 = 1;
    let bit: i64 = one << b;
    if (pressed) { PAD_BTN = PAD_BTN & (bit ^ 0xFFFF); }
    else { PAD_BTN = PAD_BTN | bit; }
}

function padWriteByte(v: i64) => void {
    let rx: i64 = 255;
    let ack: bool = false;
    if ((SIO_CTRL & 0x2000) != 0) {
        PAD_IDX = 0;                                  // port 2: nothing connected
    } else if (PAD_IDX == 0) {
        if (v == 1) { PAD_IDX = 1; ack = true; }      // 0x81 (memory card) gets no answer
    } else if (PAD_IDX == 1) {
        rx = 0x41;                                    // digital pad id (all commands answered like a poll)
        PAD_IDX = 2;
        ack = true;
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
    } else {
        PAD_IDX = 0;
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
    if ((v & 0x40) != 0) {                            // reset
        SIO_STAT = 5;
        SIO_CTRL = 0;
        SIO_MODE = 0;
        PAD_IDX = 0;
        PAD_ACKT = 0;
        return;
    }
    if ((v & 0x10) != 0) { SIO_STAT = SIO_STAT - (SIO_STAT & 0x280); }    // ACK: clear IRQ flag (bit 9) and DSR (bit 7)
    if ((v & 2) == 0) { PAD_IDX = 0; PAD_ACKT = 0; }              // DTR low = deselected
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
    if (PAD_ACKT > 0) {
        PAD_ACKT = PAD_ACKT - cyc;
        if (PAD_ACKT <= 0) {
            PAD_ACKT = 0;
            SIO_STAT = SIO_STAT | 0x280;
            if ((SIO_CTRL & 0x1000) != 0) { irqRaise(7); }
        }
    }
}
