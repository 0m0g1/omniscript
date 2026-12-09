// PROBE: h05d - `s == t` for two interface pointers to one object
// ASKS: h05d - `s == t` for two interface pointers to one object
// EXPECT-EXIT: 0
// EXPECT-OUT: 4
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

class Plain {
    public r: i64;
}

function main() => int {
    let c: Circle = Circle { r: 3 };
    let s: Shape* = &c;
    let t: Shape* = &c;
    if (s == t) { Console.println(4); }
    return 0;
}
