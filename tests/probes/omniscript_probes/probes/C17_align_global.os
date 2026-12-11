// PROBE: C17_align_global
// WHAT: global u8[4096] align(4096): address & 4095
// EXPECT: C17=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

let PAGE17: u8[4096] align(4096);

function main() => int {
    let p: u8* = &PAGE17[0];
    let a: u64 = p as u64;
    let m: u64 = a & 4095;
    let v: i64 = m;
    R("C17", v);
    return 0;
}
