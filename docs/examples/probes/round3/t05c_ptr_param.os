module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R7 control: T* param with f(&b). Must pass (the documented workaround).
struct Buf { n: int = 3; }
function f(b: Buf*) => int { return b.n; }
function main() => int {
    let b: Buf;
    check("T* param, f(&b)", f(&b) as i64, 3);
    return 0;
}
