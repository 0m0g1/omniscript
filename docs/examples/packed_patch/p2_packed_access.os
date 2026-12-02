// EXPECT: runs; prints 4660 and 99 (field reads/writes at unaligned offsets)
module Console = import "standard/1/Console.os";

packed struct P { a: u8; b: u64; c: u8; }

function main() => int {
    let p: P;
    p.a = 7;
    p.b = 4660;
    p.c = 99;
    Console.println(`${p.b}`);
    Console.println(`${p.c as int}`);
    return 0;
}
