// PROBE: g02 - implicit upcast with a struct and a class, same function
// ASKS: do both promise forms (in-header `can`, free-form `can`) convert in an argument?
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
// EXPECT-OUT: 27
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

struct Sq { s: i64; area() => i64 { return this.s * this.s; } }
Sq can Shape;

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

function show(s: Shape*) => void {
    Console.println(s.area());
}

function main() => int {
    let a: Sq = Sq { s: 4 };
    let c: Circle = Circle { r: 3 };
    show(&a);
    show(&c);
    return 0;
}
