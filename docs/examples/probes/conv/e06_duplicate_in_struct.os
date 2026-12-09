// PROBE: e06 - duplicate hook inside the struct body
// ASKS: two `can as i64` in one struct body: clear compile error naming the type and target?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can as i64 { return this.v; }
    can as i64 { return this.v + 1; }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    let n = m as i64;
    Console.println("should not run");
    return 0;
}
