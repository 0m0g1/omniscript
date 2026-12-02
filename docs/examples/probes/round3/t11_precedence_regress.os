module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Regression for the precedence fix (also covered by p17). Must all pass.
function main() => int {
    check("1 + 2 << 3", 1 + 2 << 3, 24);
    check("1 | 6 ^ 3 & 2", 1 | 6 ^ 3 & 2, 5);
    check("4 | 1 << 2", 4 | 1 << 2, 4);
    check("(x & 4) == 4 style", 6 & 4 == 4 ? 1 : 0, 1);
    let a: int = 0x12; let b: int = 0x34;
    check("a | b << 8", (a | b << 8) as i64, 0x3412);
    return 0;
}
