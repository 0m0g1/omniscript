// PROBE: h06 - `s == &c` compares an interface pointer with a Circle*
// ASKS: is `I* == T*` accepted by the front end and compared by object pointer?
// EXPECT-EXIT: 0
// EXPECT-OUT: 201
// EXPECT-OUT: 202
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
    if (s == &a) { Console.println(201); }
    if (s != &b) { Console.println(202); }
    return 0;
}
