// PROBE: G01_constrained_explicit
// WHAT: add<i32>(5, 6)
// EXPECT: G01=11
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
    let r = add<i32>(5, 6);
    let v: i64 = r;
    R("G01", v);
    return 0;
}
