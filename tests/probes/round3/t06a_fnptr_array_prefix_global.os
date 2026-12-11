module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R8: prefix array-of-fn-pointer type as a GLOBAL (ParseTypes.cpp appears to support [N]fn(..) => R).
function inc(x: int) => int { return x + 1; }
function dbl(x: int) => int { return x * 2; }
let T: [2]fn(int) => int;
function main() => int {
    T[0] = inc;
    T[1] = dbl;
    check("T[0](5)", T[0](5) as i64, 6);
    check("T[1](5)", T[1](5) as i64, 10);
    return 0;
}
