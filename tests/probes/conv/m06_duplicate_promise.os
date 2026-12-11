// PROBE: m06 - same interface listed twice
// ASKS: duplicate-promise error?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
struct Sq can Shape, Shape { side: f64; area() => f64 { return 1.0; } }

function main() => int {
    Console.println("should not run");
    return 0;
}
