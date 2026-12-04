// PROBE: T12_i64_over
// WHAT: i64 = 9223372036854775808 (one past max): error or wrap?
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
    let x: i64 = 9223372036854775808;
    R("T12", x);
    return 0;
}
