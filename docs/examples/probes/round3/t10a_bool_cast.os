module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R10: && / || with bool operands inside a cast. Want 1.
function main() => int {
    let r: i64 = (true || false && false) as i64;
    check("(true || false && false) as i64", r, 1);
    return 0;
}
