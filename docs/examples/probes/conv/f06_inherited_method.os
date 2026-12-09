// PROBE: f06 - the itable slot is an inherited method
// ASKS: does the slot point at Base.area when Derived only inherits it?
// EXPECT-EXIT: 0
// EXPECT-OUT: 7
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Base { public area() => i64 { return 7; } }
class Derived : Base can Shape { public n: i64; }

function main() => int {
    let d: Derived = Derived { n: 1 };
    let s: Shape* = (&d) as Shape*;
    Console.println(s.area());
    return 0;
}
