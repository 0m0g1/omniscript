module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// p16 corrected expectation: NO fall-through, so r == 1.
function main() => int {
    let x: int = 1;
    let r: int = 0;
    switch (x) {
        case 1: r = r + 1;
        case 2: r = r + 10; break;
        default: r = 99; break;
    }
    check("no fall-through", r as i64, 1);
    return 0;
}
