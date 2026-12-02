module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R5: p + n with NO type annotation (does the context type leak into the literal?).
let B: u8[8];
function main() => int {
    B[0] = 0x78; B[1] = 0x56; B[2] = 0x34; B[3] = 0x12;
    let p: u8* = B;
    let q = p + 2;
    check("p + 2 (no annotation)", q[0] as i64, 0x34);
    return 0;
}
