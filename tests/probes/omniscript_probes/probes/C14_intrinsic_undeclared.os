// PROBE: C14_intrinsic_undeclared
// WHAT: volatile_load_u32 used without a declaration (guide: Callable not found)
// EXPECT: ERROR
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
    let v: i64 = volatile_load_u32(&buf[0]);
    R("C14", v);
    return 0;
}
