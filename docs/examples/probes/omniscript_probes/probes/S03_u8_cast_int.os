// PROBE: S03_u8_cast_int
// WHAT: u8 200 `as int`
// EXPECT: S03=200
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
    let c: int = x as int;
    let v: i64 = c;
    R("S03", v);
    return 0;
}
