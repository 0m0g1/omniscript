module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R5 untested: reinterpret u8 array as u32* (little-endian expected 0x12345678).
let B: u8[8];
function main() => int {
    B[0] = 0x78; B[1] = 0x56; B[2] = 0x34; B[3] = 0x12;
    let w: u32* = B as u32*;
    check("B as u32*", w[0] as i64, 0x12345678);
    return 0;
}
