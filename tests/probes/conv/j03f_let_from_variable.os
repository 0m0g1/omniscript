// patch/probes/iface/j03f_let_from_variable.os
// 'let s: Shape* = p;' where p is a Circle* VARIABLE (not &c). Top level, no function, no safe.
// h01 used '= &c' and passes; j03d/j03e fail with a parameter as initializer.
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

let c = Circle { r: 4 };
let p: Circle* = &c;
let s: Shape* = p;
Console.println(s.area());
