module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Control: switch on int with const labels (the documented workaround). Must pass.
const OP_ADD: int = 0;
const OP_SUB: int = 1;
function main() => int {
    let x: int = 1;
    let r: i64 = 0;
    switch (x) {
        case OP_ADD: r = 10; break;
        case OP_SUB: r = 20; break;
        default: r = 99; break;
    }
    check("switch const labels", r, 20);
    return 0;
}
