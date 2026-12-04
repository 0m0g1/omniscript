// PROBE: V04_ir_intrinsics
// WHAT: IR -O 2: volatile_load/store intrinsics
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

intrinsic fn volatile_load_u32(p: u32*) => u32;
intrinsic fn volatile_store_u32(p: u32*, v: u32) => void;

function main() => int {
    let buf: u32[2];
    volatile_store_u32(&buf[0], 42);
    let v: i64 = volatile_load_u32(&buf[0]);
    R("V04", v);
    return 0;
}
