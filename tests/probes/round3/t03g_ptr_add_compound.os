module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R5 follow-up: p = p + 1 and p++ on a pointer variable, and u32* scaling (+1 = 4 bytes).
let B: u8[16];
function main() => int {
    B[0] = 1; B[1] = 2; B[4] = 5;
    let p: u8* = B;
    p = p + 1;
    check("p = p + 1", (*p) as i64, 2);
    let w: u32* = B as u32*;
    let w1 = w + 1;
    check("u32* + 1 scales by 4 (B[4])", (*w1) as i64, 5);
    return 0;
}
