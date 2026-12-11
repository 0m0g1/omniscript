// PROBE: P02_unpacked_plain
// WHAT: same fields, not packed (guide: 16)
// EXPECT: P02=16
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct Idtr2 { limit: u16; base: u64; }

function main() => int {
    let v: i64 = sizeof(Idtr2) as i64;
    R("P02", v);
    return 0;
}
