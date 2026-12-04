// PROBE: C13b_intrinsic_braces
// WHAT: volatile_load/store declared with the `{ }` form
// EXPECT: C13b=42
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

intrinsic fn volatile_load_u32(p: u32*) => u32 { }
intrinsic fn volatile_store_u32(p: u32*, v: u32) => void { }

function main() => int {
    let buf: u32[2];
    buf[0] = 1;
    volatile_store_u32(&buf[0], 42);
    let v: i64 = volatile_load_u32(&buf[0]);
    R("C13b", v);
    return 0;
}
