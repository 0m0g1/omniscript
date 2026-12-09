// PROBE: h03b - `return (c) as Shape*;` (explicit as, no implicit conversion)
// ASKS: does returning a fat pointer by value work at all? (separates the return upcast patch from the return path)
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
    return c as Shape*;
}

function main() => int {
    let c: Circle = Circle { r: 4 };
    let s: Shape* = make(&c);
    Console.println(s.area());
    return 0;
}
