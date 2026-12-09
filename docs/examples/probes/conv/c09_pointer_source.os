// PROBE: c09 - pointer source keeps the ordinary cast
// ASKS: does 'p as i64' on a Meters* stay a plain pointer-to-integer cast (hook NOT used)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK pointer
// EXPECT-NOT-OUT: HOOK USED
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can as i64 { Console.println("HOOK USED"); return 0; }
}

function main() => int {
    let m: Meters;
    m.v = 1;
    let p: Meters* = &m;
    let addr = p as i64;
    if (addr != 0) { Console.println("OK pointer"); }
    return 0;
}
