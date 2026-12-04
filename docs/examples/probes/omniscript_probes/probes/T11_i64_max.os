// PROBE: T11_i64_max
// WHAT: i64 = 9223372036854775807 (max)
// EXPECT: T11=9223372036854775807
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i64 = 9223372036854775807;
    R("T11", x);
    return 0;
}
