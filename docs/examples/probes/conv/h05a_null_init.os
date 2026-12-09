// PROBE: h05a - `let n: Shape* = nullptr;` and nothing else
// ASKS: h05a - `let n: Shape* = nullptr;` and nothing else
// EXPECT-EXIT: 0
// EXPECT-OUT: 1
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
    Console.println(1);
    return 0;
}
