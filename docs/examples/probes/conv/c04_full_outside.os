// PROBE: c04 - full form outside the struct
// ASKS: does 'Meters can as i64 () => i64 { }' written after the struct work?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

Meters can as i64 () => i64 { return this.v; }

function main() => int {
    let m: Meters;
    m.v = 42;
    if ((m as i64) == 42) { Console.println("OK 42"); }
    return 0;
}
