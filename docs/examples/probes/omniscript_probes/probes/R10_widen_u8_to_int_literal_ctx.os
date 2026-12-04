// PROBE: R10_widen_u8_to_int_literal_ctx
// WHAT: u8 200 passed to an `int` parameter
// EXPECT: R10=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function r10(a: int) => i64 { let v: i64 = a; return v; }

function main() => int {
    let v: i64 = r10(200);
    R("R10", v);
    return 0;
}
