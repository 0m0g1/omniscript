// PROBE: W14_u16_ops
// WHAT: u16 40000: / 3 and % 7
// EXPECT: W14a=13333,W14b=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u16 = 40000;
    let a: int = x / 3;
    let c: int = x % 7;
    let va: i64 = a;
    let vc: i64 = c;
    R("W14a", va);
    R("W14b", vc);
    return 0;
}
