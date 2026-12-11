// PROBE: P04_packed_generic_u64
// WHAT: packed generic Box<u64> sizeof (expect 9)
// EXPECT: P04=9
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Box04<T> { a: u8; b: T; }

function main() => int {
    let v: i64 = sizeof(Box04<u64>) as i64;
    R("P04", v);
    return 0;
}
