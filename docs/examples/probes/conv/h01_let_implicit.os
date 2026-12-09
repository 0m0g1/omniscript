// PROBE: h01 - `let s: Shape* = &c;` without `as`
// ASKS: does the let initializer convert Circle* to Shape* implicitly?
// EXPECT-EXIT: 0
// EXPECT-OUT: 27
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
    Console.println(s.area());
    return 0;
}
