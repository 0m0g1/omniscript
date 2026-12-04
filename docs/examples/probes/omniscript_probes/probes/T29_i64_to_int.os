// PROBE: T29_i64_to_int
// WHAT: int = i64 variable (implicit narrowing)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let big: i64 = 5000000000;
    let n: int = big;
    let v: i64 = n;
    R("T29", v);
    return 0;
}
