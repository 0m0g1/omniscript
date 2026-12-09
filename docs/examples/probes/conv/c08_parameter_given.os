// PROBE: c08 - hook declared with a parameter
// ASKS: is 'can as i64 (x: i64) => i64' a clear error (a conversion takes no parameters)?
// EXPECT-ERR: takes no parameters
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

Meters can as i64 (x: i64) => i64 { return x; }

function main() => int {
    let m: Meters;
    let n = m as i64;
    return 0;
}
