// PROBE: m02 - method has the wrong return type
// ASKS: error says the found signature does not match the wanted one?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
struct Sq can Shape { side: f64; area() => i64 { return 1; } }

function main() => int {
    Console.println("should not run");
    return 0;
}
