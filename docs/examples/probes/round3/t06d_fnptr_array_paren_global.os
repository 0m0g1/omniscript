module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R8 old repro, expected to be a syntax error (kept so the log shows the exact message).
function inc(x: int) => int { return x + 1; }
let T: (fn(int) => int)[2];
function main() => int {
    T[0] = inc;
    check("paren form", T[0](5) as i64, 6);
    return 0;
}
