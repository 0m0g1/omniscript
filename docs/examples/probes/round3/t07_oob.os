module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// R9: out-of-bounds behaviour. Informational: prints values, then see the notes.
let A: i64[4];
let Z: i64[4];
function main() => int {
    Z[0] = 5;
    A[4] = 99;
    Console.println(`A[4] read back = ${A[4]}   (99 = stored somewhere)`);
    Console.println(`Z[0] = ${Z[0]}   (5 = no overlap, 99 = adjacent overwrite)`);
    let L: u8[4];
    L[4] = 7;
    Console.println(`local u8 L[4] read back = ${L[4] as i64}`);
    return 0;
}
