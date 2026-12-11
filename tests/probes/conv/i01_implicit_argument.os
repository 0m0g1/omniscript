// PROBE: i01 - implicit conversion of a call argument
// ASKS: does f(m) convert a Meters to i64 when Meters has 'can implicit as i64'?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can implicit as i64 { return this.v; }
}

function f(x: i64) => void {
    if (x == 42) { Console.println("OK 42"); }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    f(m);
    return 0;
}
