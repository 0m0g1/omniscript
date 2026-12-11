// PROBE: W27_u16_to_int
// WHAT: u16 40000 -> int variable
// EXPECT: W27=40000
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
    let c: int = x;
    let v: i64 = c;
    R("W27", v);
    return 0;
}
