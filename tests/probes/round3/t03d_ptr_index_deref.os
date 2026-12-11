module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R5 untested items: p[i], *p, &B[3].
let B: u8[8];
function main() => int {
    B[0] = 0x78; B[1] = 0x56; B[2] = 0x34; B[3] = 0x12;
    let p: u8* = B;
    check("*p", (*p) as i64, 0x78);
    check("p[1]", p[1] as i64, 0x56);
    let r: u8* = &B[3];
    check("&B[3] deref", (*r) as i64, 0x12);
    return 0;
}
