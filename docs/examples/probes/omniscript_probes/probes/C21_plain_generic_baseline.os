// PROBE: C21_plain_generic_baseline
// WHAT: sizeof(plain Box<u32>{u8,T}) should be 8
// EXPECT: C21=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct Box21<T> { a: u8; b: T; }

function main() => int {
    let v: i64 = sizeof(Box21<u32>) as i64;
    R("C21", v);
    return 0;
}
