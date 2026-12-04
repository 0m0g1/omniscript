// PROBE: T15_param_i8
// WHAT: literal 200 passed to an i8 parameter
// EXPECT: T15=-56
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f15(a: i8) => i64 { let v: i64 = a; return v; }

function main() => int {
    let v: i64 = f15(200);
    R("T15", v);
    return 0;
}
