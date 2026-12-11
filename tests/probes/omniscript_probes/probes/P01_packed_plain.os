// PROBE: P01_packed_plain
// WHAT: packed struct Idtr { u16; u64 } sizeof (guide: 10)
// EXPECT: P01=10
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Idtr { limit: u16; base: u64; }

function main() => int {
    let v: i64 = sizeof(Idtr) as i64;
    R("P01", v);
    return 0;
}
