// PROBE: f04 - unchecked downcast I* to T*
// ASKS: does `s as Circle*` give back the original object pointer?
// EXPECT-EXIT: 0
// EXPECT-OUT: 3
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

function main() => int {
    let c: Circle = Circle { r: 3 };
    let s: Shape* = (&c) as Shape*;
    let back: Circle* = s as Circle*;
    Console.println(back.r);
    return 0;
}
