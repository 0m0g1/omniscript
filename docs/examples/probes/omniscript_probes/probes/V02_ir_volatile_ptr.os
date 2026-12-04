// PROBE: V02_ir_volatile_ptr
// WHAT: IR -O 2: volatile u32* pointer
// EXPECT: IR
// MODE: ir
// GREP: load volatile
// GREP: store volatile
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let buf: u32[2];
    buf[0] = 5;
    let p: volatile u32* = &buf[0];
    p[0] = 9;
    let v: i64 = p[0];
    R("V02", v);
    return 0;
}
