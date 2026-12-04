// PROBE: S02_u8_cast_i64
// WHAT: u8 200 `as i64`
// EXPECT: S02=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u8 = 200;
    let v: i64 = x as i64;
    R("S02", v);
    return 0;
}
