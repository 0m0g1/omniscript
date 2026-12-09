// PROBE: i04 - an exact overload wins over a conversion
// ASKS: with show(i64) and show(Meters), does show(m) pick show(Meters)?
// EXPECT-EXIT: 0
// EXPECT-OUT: exact
// EXPECT-NOT-OUT: converted
module Console = import "standard/1/Console.os";

struct Meters {
    v: i64;
    can implicit as i64 { return this.v; }
}

function show(x: i64) => void { Console.println("converted"); }
function show(x: Meters) => void { Console.println("exact"); }

function main() => int {
    let m: Meters;
    m.v = 1;
    show(m);
    return 0;
}
