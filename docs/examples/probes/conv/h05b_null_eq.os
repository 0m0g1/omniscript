// PROBE: h05b - `n == nullptr` on a null interface pointer
// ASKS: h05b - `n == nullptr` on a null interface pointer
// EXPECT-EXIT: 0
// EXPECT-OUT: 2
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
    let n: Shape* = nullptr;
    if (n == nullptr) { Console.println(2); }
    return 0;
}
