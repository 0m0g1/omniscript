// PROBE: S14_u8_plus_u8_cast
// WHAT: (a as int) + (b as int): the documented workaround
// EXPECT: S14=260
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u8 = 250;
    let b: u8 = 10;
    let c: int = (a as int) + (b as int);
    let v: i64 = c;
    R("S14", v);
    return 0;
}
