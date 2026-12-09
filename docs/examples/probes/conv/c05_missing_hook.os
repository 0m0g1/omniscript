// PROBE: c05 - no hook defined
// ASKS: is 'm as i64' with no 'can as i64' a clear compile error (not a crash or a garbage cast)?
// EXPECT-ERR: no conversion
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }

function main() => int {
    let m: Meters;
    m.v = 42;
    let n = m as i64;
    Console.println("should not run");
    return 0;
}
