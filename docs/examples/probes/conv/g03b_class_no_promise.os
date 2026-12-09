// PROBE: g03b - same as g03 but Dog is a class
// ASKS: is the "does not promise interface" error reported for a class? (separates struct from class in g03)
// EXPECT-EXIT: 1
// EXPECT-ERR: does not promise interface
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Dog { public n: i64; public area() => i64 { return 1; } }

function show(s: Shape*) => void {
    Console.println(s.area());
}

function main() => int {
    let d: Dog = Dog { n: 1 };
    show(&d);
    return 0;
}
