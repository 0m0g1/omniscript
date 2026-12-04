// PROBE: G02_constrained_typed_vars
// WHAT: add(a, b) with int variables
// EXPECT: G02=11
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
    let a: int = 5;
    let b: int = 6;
    let r = add(a, b);
    let v: i64 = r;
    R("G02", v);
    return 0;
}
