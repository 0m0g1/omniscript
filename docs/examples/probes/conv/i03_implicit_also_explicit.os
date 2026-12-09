// PROBE: i03 - an implicit hook also works with 'as'
// ASKS: does 'm as i64' use a 'can implicit as i64' hook?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can implicit as i64 () => i64 { return this.v; }
}

function main() => int {
    let m: Meters;
    m.v = 42;
    if ((m as i64) == 42) { Console.println("OK 42"); }
    return 0;
}
