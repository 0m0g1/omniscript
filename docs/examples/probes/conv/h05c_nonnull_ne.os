// PROBE: h05c - `s != nullptr` on a real interface pointer
// ASKS: h05c - `s != nullptr` on a real interface pointer
// EXPECT-EXIT: 0
// EXPECT-OUT: 3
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
    if (s != nullptr) { Console.println(3); }
    return 0;
}
