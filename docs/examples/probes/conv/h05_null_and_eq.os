// PROBE: h05 - nullptr init, `==` / `!=` on interface pointers, assigning nullptr
// ASKS: does `I* = nullptr` get the fat type; do ==/!= compare object pointers?
// EXPECT-EXIT: 0
// EXPECT-OUT: 101
// EXPECT-OUT: 102
// EXPECT-OUT: 103
// EXPECT-OUT: 104
// EXPECT-OUT: 105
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
    let n: Shape* = nullptr;
    let s: Shape* = &c;
    let t: Shape* = &c;
    if (n == nullptr) { Console.println(101); }
    if (s != nullptr) { Console.println(102); }
    if (s == t) { Console.println(103); }
    s = nullptr;
    if (s == nullptr) { Console.println(104); }
    if (t != s) { Console.println(105); }
    return 0;
}
