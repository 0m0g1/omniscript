// PROBE: C20_packed_generic
// WHAT: sizeof(packed Box<u32>{u8,T}) should be 5
// EXPECT: C20=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Box20<T> { a: u8; b: T; }

function main() => int {
    let v: i64 = sizeof(Box20<u32>) as i64;
    R("C20", v);
    return 0;
}
