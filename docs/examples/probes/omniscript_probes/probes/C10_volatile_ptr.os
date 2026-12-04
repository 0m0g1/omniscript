// PROBE: C10_volatile_ptr
// WHAT: volatile u32* to a local array (run)
// EXPECT: C10=9
// MODE: run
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
    let v: i64 = buf[0];
    R("C10", v);
    return 0;
}
