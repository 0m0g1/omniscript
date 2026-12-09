// PROBE: h04 - `return` upcast inside an `if` body
// ASKS: does the enclosing return type reach a return nested in an if?
// EXPECT-EXIT: 0
// EXPECT-OUT: 75
// EXPECT-OUT: 12
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

class Plain {
    public r: i64;
}

function pick(a: Circle*, b: Circle*, k: i64) => Shape* {
    if (k == 1) {
        return a;
    }
    return b;
}

function main() => int {
    let a: Circle = Circle { r: 5 };
    let b: Circle = Circle { r: 2 };
    Console.println(pick(&a, &b, 1).area());
    Console.println(pick(&a, &b, 2).area());
    return 0;
}
