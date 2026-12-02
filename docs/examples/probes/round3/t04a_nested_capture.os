module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R6: nested fn capturing an enclosing local. Currently: runtime error. Want 15 if intended.
function outer() => i64 {
    let base: int = 10;
    function inner(x: int) => int { return x + base; }
    return inner(5) as i64;
}
function main() => int {
    check("nested fn captures local", outer(), 15);
    return 0;
}
