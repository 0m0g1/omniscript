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
let B: u8[8];
function main() => int {
    B[0] = 0x78; B[1] = 0x56; B[2] = 0x34; B[3] = 0x12;
    let p: u8* = B;
    check("p[i]", p[1], 0x56);
    check("*p", *p, 0x78);
    let q: u8* = p + 2;
    check("p + 2", q[0], 0x34);
    let r: u8* = &B[3];
    check("&B[3]", *r, 0x12);
    check("ptr diff", (r - p) as i64, 3);
    let w: u32* = B as u32*;
    check("u8* as u32* (LE)", w[0] as i64, 0x12345678);
    return 0;
}
