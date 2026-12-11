module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R3: global init int -> i64 via non-constant expression. Want: ok after the IRGen patch.
const BASE: int = 0x100;
let G1: i64 = BASE + 4;
function main() => int {
    check("global i64 = int const + 4", G1, 260);
    return 0;
}
