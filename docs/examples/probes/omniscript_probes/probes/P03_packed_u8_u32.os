// PROBE: P03_packed_u8_u32
// WHAT: packed struct { u8; u32 } sizeof
// EXPECT: P03=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Q03 { a: u8; b: u32; }

function main() => int {
    let v: i64 = sizeof(Q03) as i64;
    R("P03", v);
    return 0;
}
