// PROBE: C18_align_local
// WHAT: local u8[64] align(64): address & 63
// EXPECT: C18=0
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f18() => i64 {
    let buf: u8[64] align(64);
    let p: u8* = &buf[0];
    let a: u64 = p as u64;
    let m: u64 = a & 63;
    let v: i64 = m;
    return v;
}

function main() => int {
    let v: i64 = f18();
    R("C18", v);
    return 0;
}
