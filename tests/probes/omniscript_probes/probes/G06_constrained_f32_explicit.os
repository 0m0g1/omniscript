// PROBE: G06_constrained_f32_explicit
// WHAT: add<f32>(1.5, 2.5) -> 4
// EXPECT: G06=4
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
    let r = add<f32>(1.5, 2.5);
    let v: i64 = r as i64;
    R("G06", v);
    return 0;
}
