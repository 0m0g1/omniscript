// PROBE: Q05_cast_u16_sum
// WHAT: (a as int) + (b as int) with u16 40000 + 30000
// EXPECT: Q05=70000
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
    let c: int = (a as int) + (b as int);
    let v: i64 = c;
    R("Q05", v);
    return 0;
}
