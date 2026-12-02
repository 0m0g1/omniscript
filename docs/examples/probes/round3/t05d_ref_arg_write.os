module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R7: writes through a T& must reach the caller's variable (want 9).
struct Buf { n: int = 3; }
function setIt(b: Buf&) => void { b.n = 9; }
function main() => int {
    let b: Buf;
    setIt(b);
    check("write through T&", b.n as i64, 9);
    return 0;
}
