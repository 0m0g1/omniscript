// n64_run.os  Headless runner: boots a ROM, runs until the core stops (n64Todo) or MAX_FRAMES, then reports.
// Run from the project root:   os n64_run.os
// Edit ROM_PATH below. A "n64 STOP at PC=... : <what>" line tells you which block to write next.
module N64 = import "n64.os";
module Console = import "standard/1/Console.os";

const ROM_PATH: char* = "docs/examples/n64/rom.z64";
const MAX_FRAMES: int = 600;

function main() => int {
    if (!N64.n64Boot(ROM_PATH)) { return 1; }
    N64.n64SetDebug(true);
    let f: int = 0;
    while (f < MAX_FRAMES && !N64.n64Halted()) {
        N64.n64Frame();
        f = f + 1;
        if (f % 60 == 0) {
            Console.print("n64: frame ");
            Console.print("  PC=");
            N64.n64PrintPC();
        }
    }
    let px: u8* = N64.n64Pixels();
    let lit: int = 0;
    let n: int = N64.n64Width() * N64.n64Height() * 4;
    for (let i: int = 0; i < n; i = i + 4) {
        if (px[i] != 0 || px[i + 1] != 0 || px[i + 2] != 0) { lit = lit + 1; }
    }
    Console.print("n64: frames run ");
    Console.println(N64.n64Frames() as i64);
    Console.print("n64: non-black pixels in the last picture ");
    Console.println(lit as i64);
    return 0;
}
