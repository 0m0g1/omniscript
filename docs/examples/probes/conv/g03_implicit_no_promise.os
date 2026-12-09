// PROBE: g03 - passing a type that does not promise the interface, without `as`
// ASKS: is the "does not promise interface" error reported instead of the generic mismatch?
// EXPECT-EXIT: 1
// EXPECT-ERR: does not promise interface
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

struct Dog { n: i64; area() => i64 { return 1; } }

function show(s: Shape*) => void {
    Console.println(s.area());
}

function main() => int {
    let d: Dog = Dog { n: 1 };
    show(&d);
    return 0;
}
