// PROBE: f03 - an I* passed to and used inside a function
// ASKS: does the fat pointer survive as a parameter (by-value struct) and still dispatch?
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
    show((&c) as Shape*);
    return 0;
}
