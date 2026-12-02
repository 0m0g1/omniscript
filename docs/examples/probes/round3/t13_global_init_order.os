module Console = import "standard/1/Console.os";
function check(name: char*, got: i64, want: i64) => void {
    if (got == want) { Console.println(`${name} ok`); }
    else { Console.println(`${name} FAIL got ${got} want ${want}`); }
}
// Does the global-init function run before main at all? Prints the raw value read inside main
// and at file level (file-level statements run before main).
const BASE: int = 0x100;
let GC: int = BASE + 4;
Console.println(`file level: GC = ${GC}`);
function main() => int {
    Console.println(`in main:    GC = ${GC}`);
    return 0;
}
