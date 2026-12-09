// PROBE: c06 - full form with a different return type
// ASKS: does 'can as i64 () => f64' give an error naming both types?
// EXPECT-ERR: returns
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

Meters can as i64 () => f64 { return 1.5; }

function main() => int {
    let m: Meters;
    let n = m as i64;
    return 0;
}
