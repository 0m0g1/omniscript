module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R10: int operands to && / || inside a cast (guide open probe). Informational.
function main() => int {
    let r: i64 = (1 && 1) as i64;
    check("(1 && 1) as i64", r, 1);
    return 0;
}
