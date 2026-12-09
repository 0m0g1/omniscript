// PROBE: S03a - constant out-of-range index on a fixed array (read).
// ASKS: compile error, silent garbage, or crash? A safe-mode check must replace whichever this is.
module Console = import "standard/1/Console.os";

function main() => int {
    let a: int[4];
    a[0] = 10; a[1] = 11; a[2] = 12; a[3] = 13;
    Console.println("before");
    Console.flush();
    let v: int = a[9];
    Console.println(`a[9] = ${v}`);
    return 0;
}
