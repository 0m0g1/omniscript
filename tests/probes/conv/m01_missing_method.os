// PROBE: m01 - promised method is missing
// ASKS: error naming type, interface and the missing signature?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
struct Sq can Shape { side: f64; }

function main() => int {
    Console.println("should not run");
    return 0;
}
