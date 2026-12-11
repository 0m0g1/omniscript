module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R3: unsigned source must zero-extend, not sign-extend. Want 2147483649.
const UB: u32 = 0x80000000;
let G: i64 = UB + 1;
function main() => int {
    check("global i64 = u32 const + 1", G, 2147483649);
    return 0;
}
