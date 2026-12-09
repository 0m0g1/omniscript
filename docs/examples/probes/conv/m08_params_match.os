// PROBE: m08 - method with parameters matches exactly
// ASKS: no error, runs?
module Console = import "standard/1/Console.os";

interface Scaler { scale(f: f64, n: i64) => f64; }
struct Sq can Scaler {
    side: f64;
    scale(f: f64, n: i64) => f64 { return f * 2.0; }
}

function main() => int {
    let s: Sq;
    if (s.scale(1.5, 1) == 3.0) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
