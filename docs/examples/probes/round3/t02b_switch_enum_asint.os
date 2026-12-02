module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R4 variant: switch on (o as int) with enum labels.
enum Op { Add, Sub, Mul }
function main() => int {
    let o: Op = Op.Sub;
    let r: i64 = 0;
    switch (o as int) {
        case Op.Add: r = 1; break;
        case Op.Sub: r = 2; break;
        default: r = 9; break;
    }
    check("switch (o as int) with enum labels", r, 2);
    return 0;
}
