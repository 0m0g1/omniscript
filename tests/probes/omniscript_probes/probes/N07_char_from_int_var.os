// PROBE: N07_char_from_int_var
// WHAT: char = int variable 321 (round 1 literal gave -59 = 0xC5, UTF-8 lead byte of U+0141?)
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
    let c: char = n;
    let v: i64 = c;
    R("N07", v);
    return 0;
}
