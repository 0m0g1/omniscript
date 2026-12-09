// PROBE: i07 - two converted arguments and one plain
// ASKS: does add(a, 1, b) convert both Meters and keep the plain i64?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 53
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can implicit as i64 { return this.v; }
}

function add(x: i64, y: i64, z: i64) => i64 { return x + y + z; }

function main() => int {
    let a: Meters;
    let b: Meters;
    a.v = 42;
    b.v = 10;
    if (add(a, 1, b) == 53) { Console.println("OK 53"); }
    return 0;
}
