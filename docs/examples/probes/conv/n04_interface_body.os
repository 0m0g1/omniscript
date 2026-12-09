// PROBE: n04 - interface member with a body
// ASKS: clear syntax error (v1: signatures only)?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => f64 { return 1.0; } }

function main() => int {
    Console.println("should not run");
    return 0;
}
