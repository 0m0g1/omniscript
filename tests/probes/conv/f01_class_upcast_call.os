// PROBE: f01 - class upcast to I* and a call through it
// ASKS: does `(&c) as Shape*` build the fat pointer and does `s.area()` reach Circle.area through the table?
// EXPECT-EXIT: 0
// EXPECT-OUT: 27
// EXPECT-OUT: 6
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; scale(k: i64) => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
    public scale(k: i64) => i64 { return this.r * k; }
}

function main() => int {
    let c: Circle = Circle { r: 3 };
    let s: Shape* = (&c) as Shape*;
    Console.println(s.area());
    Console.println(s.scale(2));
    return 0;
}
