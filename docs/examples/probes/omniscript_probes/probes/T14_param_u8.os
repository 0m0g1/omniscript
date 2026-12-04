// PROBE: T14_param_u8
// WHAT: literal 300 passed to a u8 parameter
// EXPECT: T14=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f14(a: u8) => i64 { let v: i64 = a; return v; }

function main() => int {
    let v: i64 = f14(300);
    R("T14", v);
    return 0;
}
