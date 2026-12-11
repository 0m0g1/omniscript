module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Round-3 finding: ALL non-constant global initializers read back 0 (even the explicit-cast one).
// This file isolates it, all with plain int so no widening is involved. Want: every line ok.
const BASE: int = 0x100;
function mk() => int { return 77; }
let GA: int = 260;            // constant literal
let GB: int = BASE;           // const global read
let GC: int = BASE + 4;       // const + literal
let GD: int = mk();           // function call
let GE: int;                  // assigned by a top-level statement
GE = BASE + 4;
let GF: i64 = 260;            // constant literal widened by the existing constant path
function main() => int {
    check("GA = 260 (literal)", GA as i64, 260);
    check("GB = BASE", GB as i64, 256);
    check("GC = BASE + 4", GC as i64, 260);
    check("GD = mk()", GD as i64, 77);
    check("GE top-level assign", GE as i64, 260);
    check("GF i64 = 260 (literal)", GF, 260);
    return 0;
}
