// PROBE: i05 - implicit hook written outside the struct, short form
// ASKS: does 'Meters can implicit as i64 { }' after the struct work for f(m)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

Meters can implicit as i64 { return this.v; }

function f(x: i64) => void {
    if (x == 42) { Console.println("OK 42"); }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    f(m);
    return 0;
}
