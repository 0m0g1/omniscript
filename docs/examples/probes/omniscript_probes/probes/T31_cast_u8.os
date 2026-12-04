// PROBE: T31_cast_u8
// WHAT: explicit 300 as u8 (documented truncation)
// EXPECT: T31=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let n: int = 300;
    let c: u8 = n as u8;
    let v: i64 = c;
    R("T31", v);
    return 0;
}
