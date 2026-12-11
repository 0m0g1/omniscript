module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Local widening int -> i64 and int -> f64 (guide section 14 open probe).
function main() => int {
    let n: int = 7;
    let x: i64 = n;
    let f: f64 = n;
    check("local i64 = int var", x, 7);
    check("local f64 = int var", f as i64, 7);
    let m: int = -3;
    let y: i64 = m;
    check("local i64 = negative int var", y, -3);
    return 0;
}
