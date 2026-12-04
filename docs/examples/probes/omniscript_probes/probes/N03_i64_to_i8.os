// PROBE: N03_i64_to_i8
// WHAT: i64 300 -> i8 variable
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
    let big: i64 = 300;
    let s: i8 = big;
    let v: i64 = s;
    R("N03", v);
    return 0;
}
