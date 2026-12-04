// PROBE: T38_cmp_i8_lit200
// WHAT: i8 -56 == literal 200 (should be false)
// EXPECT: T38=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let y: i8 = -56;
    let r: i64 = 0;
    if (y == 200) { r = 1; }
    R("T38", r);
    return 0;
}
