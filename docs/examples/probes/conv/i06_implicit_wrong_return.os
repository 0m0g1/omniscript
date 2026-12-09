// PROBE: i06 - implicit hook with a different return type
// ASKS: does 'can implicit as i64 () => f64' give an error when used?
// EXPECT-ERR: returns
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

Meters can implicit as i64 () => f64 { return 1.5; }

function f(x: i64) => void { }

function main() => int {
    let m: Meters;
    f(m);
    return 0;
}
