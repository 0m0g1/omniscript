// PROBE: p++ / --p on a pointer steps by element size (was: invalid IR `add ptr, i0`)
// ASKS: after the fix, p++ outside safe walks an int array
// EXPECT-OUT: 2 3 2
module Console = import "standard/1/Console.os";

let a: int[3] = [1, 2, 3];
function main() => int {
    let p: int* = &a[0];
    p++;
    Console.log(*p);
    p++;
    Console.log(*p);
    --p;
    Console.log(*p);
    return 0;
}
