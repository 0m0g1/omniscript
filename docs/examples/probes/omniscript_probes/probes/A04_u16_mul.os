// PROBE: A04_u16_mul
// WHAT: u16 60000 * 2 into int
// EXPECT: A04=120000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let a: u16 = 60000;
    let c: int = a * 2;
    let v: i64 = c;
    R("A04", v);
    return 0;
}
