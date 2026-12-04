// PROBE: Q08_cast_u16_i64
// WHAT: u16 40000 as i64
// EXPECT: Q08=40000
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
    let v: i64 = x as i64;
    R("Q08", v);
    return 0;
}
