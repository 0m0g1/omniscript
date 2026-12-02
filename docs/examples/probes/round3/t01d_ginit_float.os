module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R3: int expression into a float global. Want 260.
const BASE: int = 0x100;
let F: f64 = BASE + 4;
function main() => int {
    check("global f64 = int const + 4", F as i64, 260);
    return 0;
}
