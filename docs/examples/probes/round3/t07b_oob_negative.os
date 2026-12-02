module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R9: negative index. Informational.
let A: i64[4];
let Z: i64[4];
function main() => int {
    Z[3] = 5;
    A[-1] = 77;
    Console.println(`A[-1] read back = ${A[-1]}`);
    Console.println(`Z[3] = ${Z[3]}   (5 = untouched, 77 = overwritten)`);
    return 0;
}
