// PROBE: C08_constrained_infer
// WHAT: add(5, 6) with T extends i32 | i64 | f32
// EXPECT: C08=11
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function add08<T extends i32 | i64 | f32>(a: T, b: T) => T { return a + b; }

function main() => int {
    let r = add08(5, 6);
    let v: i64 = r;
    R("C08", v);
    return 0;
}
