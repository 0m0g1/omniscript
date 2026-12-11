// PROBE: h02 - `s = &b;` reassigns an interface pointer without `as`
// ASKS: does reassignment convert Circle* to Shape* and switch the object?
// EXPECT-EXIT: 0
// EXPECT-OUT: 27
// EXPECT-OUT: 12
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
    let a: Circle = Circle { r: 3 };
    let b: Circle = Circle { r: 2 };
    let s: Shape* = &a;
    Console.println(s.area());
    s = &b;
    Console.println(s.area());
    return 0;
}
