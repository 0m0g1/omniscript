module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R5 untested: pointer difference (in elements).
let B: u8[8];
function main() => int {
    let p: u8* = B;
    let q: u8* = &B[5];
    check("q - p", (q - p) as i64, 5);
    return 0;
}
