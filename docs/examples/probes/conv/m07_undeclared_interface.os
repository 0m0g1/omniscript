// PROBE: m07 - promised interface does not exist
// ASKS: error says the interface is not declared?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

struct Sq can Nope { side: f64; }

function main() => int {
    Console.println("should not run");
    return 0;
}
