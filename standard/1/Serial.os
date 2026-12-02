/// Serial.os - 16550 UART (COM ports) and raw x86 port I/O for freestanding code (UEFI apps, kernels).
/// Port I/O uses inline asm, so this module only does anything on x86 targets, and only in privileged
/// code: calling it from a normal Windows/Linux program faults. Use it with `--target uefi`.
///
///   include "standard/1/Serial.os";            // or: module Ser = import "standard/1/Serial.os";
///   serialInit(COM1);
///   serialWriteln(COM1, "hello");
///   serialWriteHex(COM1, 0xDEADBEEF as u64);

const COM1: u16 = 0x3F8;
const COM2: u16 = 0x2F8;
const COM3: u16 = 0x3E8;
const COM4: u16 = 0x2E8;

let SERIAL_HEX: char* = "0123456789ABCDEF";

// ---- raw port I/O ----------------------------------------------------------------------------------

function outb(port: u16, value: u8) => void {
    asm("out dx, al" : : "{al}"(value), "{dx}"(port));
}

function inb(port: u16) => u8 {
    return asm("in al, dx" : "={al}"(u8) : "{dx}"(port));
}

function outw(port: u16, value: u16) => void {
    asm("out dx, ax" : : "{ax}"(value), "{dx}"(port));
}

function inw(port: u16) => u16 {
    return asm("in ax, dx" : "={ax}"(u16) : "{dx}"(port));
}

function outl(port: u16, value: u32) => void {
    asm("out dx, eax" : : "{eax}"(value), "{dx}"(port));
}

function inl(port: u16) => u32 {
    return asm("in eax, dx" : "={eax}"(u32) : "{dx}"(port));
}

/// Short delay for slow devices: a write to the unused port 0x80.
function ioWait() => void {
    outb(0x80 as u16, 0 as u8);
}

// ---- 16550 UART ------------------------------------------------------------------------------------

// Register at `base + offset`.
function serialReg(base: u16, offset: int) => u16 {
    return (base + offset) as u16;
}

/// Initialise a port: 8 data bits, no parity, 1 stop bit, FIFO on. Baud = 115200 / divisor
/// (divisor 1 = 115200). Returns false when the loopback self-test fails (no UART at that port).
function serialInit(port: u16, divisor: u16 = 1) => bool {
    outb(serialReg(port, 1), 0 as u8);                       // interrupts off
    outb(serialReg(port, 3), 0x80 as u8);                    // DLAB on: divisor latch access
    outb(serialReg(port, 0), (divisor & 0xFF) as u8);        // divisor low byte
    outb(serialReg(port, 1), (divisor >> 8) as u8);          // divisor high byte
    outb(serialReg(port, 3), 0x03 as u8);                    // DLAB off, 8N1
    outb(serialReg(port, 2), 0xC7 as u8);                    // FIFO on, cleared, 14-byte threshold
    outb(serialReg(port, 4), 0x0B as u8);                    // DTR, RTS, OUT2
    outb(serialReg(port, 4), 0x1E as u8);                    // loopback mode for the self-test
    outb(serialReg(port, 0), 0xAE as u8);
    if (inb(serialReg(port, 0)) != 0xAE) {
        return false;
    }
    outb(serialReg(port, 4), 0x0F as u8);                    // normal operation
    return true;
}

/// True when the transmit buffer can take another byte.
function serialCanWrite(port: u16) => bool {
    return (inb(serialReg(port, 5)) & 0x20) != 0;
}

/// True when a received byte is waiting.
function serialCanRead(port: u16) => bool {
    return (inb(serialReg(port, 5)) & 0x01) != 0;
}

/// Send one byte, waiting for the transmitter.
function serialWriteByte(port: u16, value: u8) => void {
    while (!serialCanWrite(port)) {
    }
    outb(port, value);
}

/// Send a NUL-terminated string. '\n' is sent as "\r\n" so terminals start a new line.
function serialWrite(port: u16, text: char*) => void {
    let i: int = 0;
    while (text[i] != 0) {
        if (text[i] == '\n') {
            serialWriteByte(port, 13 as u8);
        }
        serialWriteByte(port, text[i] as u8);
        i = i + 1;
    }
}

function serialWriteln(port: u16, text: char*) => void {
    serialWrite(port, text);
    serialWriteByte(port, 13 as u8);
    serialWriteByte(port, 10 as u8);
}

/// Print `value` as 16 hex digits with a 0x prefix.
function serialWriteHex(port: u16, value: u64) => void {
    serialWriteByte(port, 48 as u8);
    serialWriteByte(port, 120 as u8);
    let i: int = 15;
    while (i >= 0) {
        let digit: int = ((value >> (i * 4)) & 0xF) as int;
        serialWriteByte(port, SERIAL_HEX[digit] as u8);
        i = i - 1;
    }
}

/// Print `value` in decimal.
function serialWriteDec(port: u16, value: u64) => void {
    if (value == 0) {
        serialWriteByte(port, 48 as u8);
        return;
    }
    let digits: u8[20];
    let count: int = 0;
    let n: u64 = value;
    while (n != 0) {
        let d: u64 = n % 10;
        digits[count] = (48 + d) as u8;
        count = count + 1;
        n = n / 10;
    }
    while (count > 0) {
        count = count - 1;
        serialWriteByte(port, digits[count]);
    }
}

/// Wait for and return one received byte.
function serialReadByte(port: u16) => u8 {
    while (!serialCanRead(port)) {
    }
    return inb(port);
}

/// Non-blocking read: stores the byte in *out and returns true, or returns false when nothing is waiting.
function serialTryRead(port: u16, out: u8*) => bool {
    if (!serialCanRead(port)) {
        return false;
    }
    out[0] = inb(port);
    return true;
}
