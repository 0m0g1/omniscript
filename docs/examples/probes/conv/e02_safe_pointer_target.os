// PROBE: e02 - hook with pointer target used in safe
// ASKS: is conversion to a pointer type rejected inside safe? (check the message is about safe/pointer, not an unrelated error)
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }
Meters can as i64* { return &this.v; }

safe function g(m: Meters) => int {
    let q = m as i64*;
    return 0;
}

function main() => int {
    let m: Meters;
    m.v = 42;
    g(m);
    Console.println("should not run");
    return 0;
}
