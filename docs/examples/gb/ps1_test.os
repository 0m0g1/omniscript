// ps1_test.os  self test without any BIOS or disc files. Run from the folder that holds ps1.os.
// Optional: put a homebrew file at test/hello.psexe to run it too.
include "ps1.os";

let FAILS: int = 0;

function check(ok: bool, name: char*) => void {
    if (ok) { Console.print("PASS  "); }
    else {
        Console.print("FAIL  ");
        FAILS = FAILS + 1;
    }
    Console.println(name);
}

function putExeWord(off: int, w: i64) => void {
    EXEBUF[off] = (w & 255) as u8;
    EXEBUF[off + 1] = ((w >> 8) & 255) as u8;
    EXEBUF[off + 2] = ((w >> 16) & 255) as u8;
    EXEBUF[off + 3] = ((w >> 24) & 255) as u8;
}

function main() => int {
    // 1. stub ROM spins at the reset vector
    biosStub();
    ps1Reset();
    ps1Run(2000);
    check(PC >= RESET_PC && PC <= RESET_PC + 8, "stub BIOS spins at 0xBFC00000");

    // 2. a program built in memory: red fill, display on, enable VBLANK interrupt, loop
    ps1Reset();
    stubKernel();
    for (let i: int = 0; i < 2048 + 64; i = i + 1) { EXEBUF[i] = 0 as u8; }
    EXE_LEN = 2048 + 64;
    putExeWord(0x10, 65536);              // pc 0x00010000
    putExeWord(0x18, 65536);              // load address
    putExeWord(0x1C, 64);                 // size: 16 instructions
    putExeWord(2048, 0x3C081F80);         // lui   t0, 0x1F80
    putExeWord(2052, 0x3C090200);         // lui   t1, 0x0200       GP0 02 fill
    putExeWord(2056, 0x352900FF);         // ori   t1, t1, 0x00FF   red
    putExeWord(2060, 2903054352);         // sw    t1, 0x1810(t0)
    putExeWord(2064, 2902464528);         // sw    zero, 0x1810(t0) x = 0, y = 0
    putExeWord(2068, 0x3C0A00F0);         // lui   t2, 0x00F0       height 240
    putExeWord(2072, 0x354A0140);         // ori   t2, t2, 0x0140   width 320
    putExeWord(2076, 2903119888);         // sw    t2, 0x1810(t0)
    putExeWord(2080, 0x3C090300);         // lui   t1, 0x0300       GP1 03: display on
    putExeWord(2084, 2903054356);         // sw    t1, 0x1814(t0)
    putExeWord(2088, 0x240B0001);         // addiu t3, zero, 1
    putExeWord(2092, 2903183476);         // sw    t3, 0x1074(t0)   I_MASK = VBLANK
    putExeWord(2096, 0x240B0401);         // addiu t3, zero, 0x401
    putExeWord(2100, 0x408B6000);         // mtc0  t3, SR
    putExeWord(2104, 0x08004000 + 14);    // j     0x00010038       (itself)
    putExeWord(2108, 0);                  // nop
    SR = 0x40000000;
    exeApply();
    ps1Frame();
    check(R[8] == 0x1F800000, "CPU ran lui");
    check(FB[0] == 255 && FB[1] == 0 && FB[2] == 0, "GPU fill reached the framebuffer");
    check(EPC >= 65536 && EPC < 65600, "VBLANK interrupt was taken");
    check(ISTAT == 0 && PC >= 65536 && PC < 65600, "handler acknowledged and returned");

    // 3. optional external homebrew
    if (ps1LoadExe("test/hello.psexe")) {
        QDBG = 1;
        for (let f: int = 0; f < 60; f = f + 1) { ps1Frame(); }
        Console.print("\nhello.psexe ran 60 frames, PC = ");
        printHex(PC);
        Console.print("\n");
    }

    if (FAILS == 0) { Console.println("all tests passed"); }
    return FAILS;
}
