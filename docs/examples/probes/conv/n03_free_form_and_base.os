// PROBE: n03 - promise after the type, and `class D : Base can I`
// ASKS: do `Sq can Shape;` and `class D : Base can Shape` parse and run?
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }

struct Sq {
    side: f64;
    area() => f64 { return this.side * this.side; }
}
Sq can Shape;

class Base { public tag() => i64 { return 1; } }
class D : Base can Shape {
    public area() => f64 { return 5.0; }
}

function main() => int {
    let s: Sq;
    s.side = 3.0;
    let d = D();
    if (s.area() == 9.0 && d.area() == 5.0 && d.tag() == 1) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
