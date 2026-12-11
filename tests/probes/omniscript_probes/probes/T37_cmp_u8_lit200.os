// PROBE: T37_cmp_u8_lit200
// WHAT: u8 200 == literal 200 (literal starts as i8: does it compare as -56?)
// EXPECT: T37=1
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
    let r: i64 = 0;
    if (x == 200) { r = 1; }
    R("T37", r);
    return 0;
}
