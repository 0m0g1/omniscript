// PROBE: N09_char_cast_321
// WHAT: 321 as char
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let n: int = 321;
    let c: char = n as char;
    let v: i64 = c;
    R("N09", v);
    return 0;
}
