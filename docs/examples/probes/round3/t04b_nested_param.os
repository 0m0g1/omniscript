module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R6 control: nested fn with value passed as a parameter. Must pass.
function outer() => i64 {
    let base: int = 10;
    function inner(x: int, b: int) => int { return x + b; }
    return inner(5, base) as i64;
}
function main() => int {
    check("nested fn, param instead of capture", outer(), 15);
    return 0;
}
