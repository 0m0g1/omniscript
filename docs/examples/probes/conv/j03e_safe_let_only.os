// patch/probes/iface/j03e_safe_let_only.os
// Safe function with only the implicit let upcast and a method call; run with --debug if it prints nothing.
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

safe function viaLet(c: Circle*) => i64 {
    let s: Shape* = c;
    return s.area();
}

let c = Circle { r: 4 };
let r: i64 = viaLet(&c);
Console.println(r);
