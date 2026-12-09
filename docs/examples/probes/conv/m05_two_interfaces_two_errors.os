// PROBE: m05 - two promised interfaces, both unmet
// ASKS: one error per interface?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
interface Named { id() => i64; }
struct Sq can Shape, Named { side: f64; }

function main() => int {
    Console.println("should not run");
    return 0;
}
