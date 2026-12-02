module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    Console.print(name);
    if (got == want) {
        Console.println(" ok");
    } else {
        Console.println(" FAIL got:");
        Console.println(got);
        Console.println("want:");
        Console.println(want);
    }
}
function main() => int {
    let a: int = 2147483647;
    a = a + 1;
    check("i32 wrap", a, -2147483647 - 1);
    let u: u32 = 0xFFFFFFFF;
    u = u + 1;
    check("u32 wrap", u as i64, 0);
    let b: int = 0x1FF;
    check("as u8", (b as u8) as i64, 255);
    let c: int = 0xFF;
    check("as i8", (c as i8) as i64, -1);
    let d: int = 0x8000;
    check("as i16", (d as i16) as i64, -32768);
    let n: int = -7;
    check("-7 / 2 (C: -3)", n / 2, -3);
    check("-7 % 2 (C: -1)", n % 2, -1);
    let m: i64 = -16;
    check("i64 >> neg is arithmetic", m >> 2, -4);
    let q: u32 = 0x80000000;
    check("u32 >> is logical", (q >> 4) as i64, 0x08000000);
    let big: i64 = 0x80000000;
    check("0x80000000 into i64", big, 2147483648);
    let w: i64 = 0x1FFFFFFFF;
    check("& 0xFFFFFFFF", w & 0xFFFFFFFF, 0xFFFFFFFF);
    let us: u32 = 1;
    let ns: int = -1;
    let r: i64 = 0;
    if (us > ns) { r = 1; }
    check("u32 1 > int -1 (C: 0)", r, 0);
    check("prec: 1 + 2 << 3 (C: 24)", 1 + 2 << 3, 24);
    check("prec: 1 | 6 ^ 3 & 2 (C: 5)", 1 | 6 ^ 3 & 2, 5);
    let ch: char = '0';
    check("char + int", (ch + 5) as i64, 53);
    let u8v: u8 = 0x81;
    let ri: int = (u8v as int) << 24;
    check("int var = (u8 as int) << 24 (C: negative)", ri as i64, -2130706432);
    check("i64 arg = (u8 as int) << 24", (u8v as int) << 24, 2164260864);
    let r64: i64 = (u8v as int) << 24;
    check("i64 var = (u8 as int) << 24", r64, 2164260864);
    let acc: i64 = 0x100;
    acc = acc | ((u8v as int) << 24);
    check("i64 | ((u8 as int) << 24)", acc, 2164260864 + 0x100);
    return 0;
}
