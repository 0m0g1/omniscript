// PROBE: S15_u16_plus_u16
// WHAT: u16 40000 + u16 30000 into int
// EXPECT: S15=70000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u16 = 40000;
    let b: u16 = 30000;
    let c: int = a + b;
    let v: i64 = c;
    R("S15", v);
    return 0;
}
