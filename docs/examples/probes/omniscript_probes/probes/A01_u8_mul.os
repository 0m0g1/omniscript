// PROBE: A01_u8_mul
// WHAT: u8 100 * 3 into int
// EXPECT: A01=300
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let a: u8 = 100;
    let c: int = a * 3;
    let v: i64 = c;
    R("A01", v);
    return 0;
}
