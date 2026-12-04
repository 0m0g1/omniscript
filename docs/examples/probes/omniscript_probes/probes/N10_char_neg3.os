// PROBE: N10_char_neg3
// WHAT: char = -3
// EXPECT: N10=-3
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: char = -3;
    let v: i64 = c;
    R("N10", v);
    return 0;
}
