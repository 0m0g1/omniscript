// PROBE: g01 - implicit upcast in a call argument (no `as`)
// ASKS: does `show(&c)` convert Circle* to Shape* because Circle promises Shape?
// EXPECT-EXIT: 0
// EXPECT-OUT: 27
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

function show(s: Shape*) => void {
    Console.println(s.area());
}

function main() => int {
    let c: Circle = Circle { r: 3 };
    show(&c);
    return 0;
}
