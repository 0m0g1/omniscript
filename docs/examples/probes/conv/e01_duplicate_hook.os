// PROBE: e01 - duplicate hook
// ASKS: two `can as i64` for one type: clear compile error?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }
Meters can as i64 { return this.v; }
Meters can as i64 { return this.v + 1; }

function main() => int {
    let m: Meters;
    m.v = 42;
    let n = m as i64;
    Console.println("should not run");
    return 0;
}
