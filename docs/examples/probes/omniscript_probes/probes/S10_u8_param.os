// PROBE: S10_u8_param
// WHAT: u8 param 200 widened inside callee
// EXPECT: S10=200
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function s10(a: u8) => i64 { let v: i64 = a; return v; }

function main() => int {
    let v: i64 = s10(200);
    R("S10", v);
    return 0;
}
