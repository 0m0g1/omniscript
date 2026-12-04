// PROBE: G05_constrained_single
// WHAT: idc(5) with T extends i32 | i64
// EXPECT: G05=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function idc<T extends i32 | i64>(v: T) => T { return v; }

function main() => int {
    let r = idc(5);
    let v: i64 = r;
    R("G05", v);
    return 0;
}
