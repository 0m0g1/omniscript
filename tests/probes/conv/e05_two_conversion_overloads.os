// PROBE: e05 - two overloads that both fit only through conversion
// ASKS: known gap. Today the first overload is taken silently (prints "i64"). Intended: compile error naming both. Becomes EXPECT-EXIT: 1 once built.
module Console = import "standard/1/Console.os";

struct Meters { v: i64; }
Meters can implicit as i64 { return this.v; }
Meters can implicit as f64 { return 1.5; }

function f(x: i64) => void { Console.println("i64"); }
function f(x: f64) => void { Console.println("f64"); }

function main() => int {
    let m: Meters;
    m.v = 42;
    f(m);
    return 0;
}
