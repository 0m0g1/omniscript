// PROBE: S03c - negative index on a fixed array (read).
// ASKS: silent garbage or crash?
module Console = import "standard/1/Console.os";

function main() => int {
    let a: int[4];
    a[0] = 10; a[1] = 11; a[2] = 12; a[3] = 13;
    let k: int = 0 - 1;
    Console.println("before"); Console.flush();
    let v: int = a[k];
    Console.println(`a[-1] = ${v}`);
    return 0;
}
