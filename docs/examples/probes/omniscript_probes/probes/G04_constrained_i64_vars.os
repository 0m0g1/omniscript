// PROBE: G04_constrained_i64_vars
// WHAT: add(a, b) with i64 variables
// EXPECT: G04=11
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function add<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }

function main() => int {
    let a: i64 = 5;
    let b: i64 = 6;
    let r = add(a, b);
    let v: i64 = r;
    R("G04", v);
    return 0;
}
