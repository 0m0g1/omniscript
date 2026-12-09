// PROBE: f05 - upcast of a type that does not promise the interface
// ASKS: is the error "Type 'Dog' does not promise interface 'Shape'" reported?
// EXPECT-EXIT: 1
// EXPECT-ERR: does not promise interface
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

struct Dog { n: i64; area() => i64 { return 1; } }

function main() => int {
    let d: Dog = Dog { n: 1 };
    let s: Shape* = (&d) as Shape*;
    Console.println(s.area());
    return 0;
}
