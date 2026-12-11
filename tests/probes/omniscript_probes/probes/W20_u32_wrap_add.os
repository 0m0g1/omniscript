// PROBE: W20_u32_wrap_add
// WHAT: u32 3e9 + 3e9 stored in u32 wraps (control)
// EXPECT: W20=1705032704
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: u32 = 3000000000;
    let b: u32 = 3000000000;
    let c: u32 = a + b;
    let v: i64 = c as i64;
    R("W20", v);
    return 0;
}
