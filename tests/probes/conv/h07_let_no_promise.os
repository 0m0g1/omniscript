// PROBE: h07 - `let s: Shape* = &p;` where Plain does not promise Shape
// ASKS: is the upcast refused for a type without `can Shape`?
// EXPECT-EXIT: 1
// EXPECT-ERR: Type mismatch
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
    let p: Plain = Plain { r: 3 };
    let s: Shape* = &p;
    Console.println(s.area());
    return 0;
}
