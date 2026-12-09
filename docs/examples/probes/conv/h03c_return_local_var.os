// PROBE: h03c - `let t: Shape* = c as Shape*; return t;`
// ASKS: does returning an interface-pointer variable work (no cast in the return itself)?
// EXPECT-EXIT: 0
// EXPECT-OUT: 48
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

class Plain {
    public r: i64;
}

function make(c: Circle*) => Shape* {
    let t: Shape* = c as Shape*;
    return t;
}

function main() => int {
    let c: Circle = Circle { r: 4 };
    let s: Shape* = make(&c);
    Console.println(s.area());
    return 0;
}
