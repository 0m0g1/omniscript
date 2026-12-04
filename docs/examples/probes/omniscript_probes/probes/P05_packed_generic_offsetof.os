// PROBE: P05_packed_generic_offsetof
// WHAT: offsetof(Box<u32>, b) (expect 1)
// EXPECT: P05=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Box05<T> { a: u8; b: T; }

function main() => int {
    let v: i64 = offsetof(Box05<u32>, b) as i64;
    R("P05", v);
    return 0;
}
