// PROBE: m03 - method has the wrong parameter type
// ASKS: same as m02 for a parameter?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Scaler { scale(f: f64) => void; }
struct Sq can Scaler { side: f64; scale(f: i64) => void { } }

function main() => int {
    Console.println("should not run");
    return 0;
}
