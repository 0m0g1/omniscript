/// `1 << i` must be computed in int, not in 8 bits (it used to be an i8 shift: poison for i >= 8).

module Console = import "standard/1/Console.os";

let fails: int = 0;

function check(name: char*, ok: bool) => void {
    if (ok) {
        Console.print("PASS  ");
    } else {
        Console.print("FAIL  ");
        fails = fails + 1;
    }
    Console.println(name);
}

function bits(rl: int) => int {
    let n: int = 0;
    for (let i: int = 0; i < 16; i = i + 1) {
        if ((rl & (1 << i)) != 0) { n = n + 1; }
    }
    return n;
}

function main() => int {
    check("bits(0x500F) is 6 (the loop must stop at 16)", bits(0x500F) == 6);
    check("bits(0xFFFF) is 16", bits(0xFFFF) == 16);
    check("bits(0x8080) is 2 (bit 7 must not sign-extend)", bits(0x8080) == 2);
    check("bits(0) is 0", bits(0) == 0);

    let s: int = 8;
    check("1 << 8 is 256", (1 << s) == 256);
    s = 20;
    check("1 << 20 is 1048576", (1 << s) == 1048576);
    let big: int = 1 << 20;
    check("let big: int = 1 << 20", big == 1048576);

    let rl: int = 0x4000;
    check("0x4000 & (1 << 14) is nonzero", (rl & (1 << 14)) != 0);

    if (fails == 0) { Console.println("ALL PASS"); }
    return fails;
}
