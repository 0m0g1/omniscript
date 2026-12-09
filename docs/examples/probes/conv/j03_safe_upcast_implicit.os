// patch/probes/iface/j03_safe_upcast_implicit.os
// Implicit upcast (let, call argument, return) inside a safe function: allowed (stage C decision).
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function areaOf(s: Shape*) => i64 { return s.area(); }

safe function viaLet(c: Circle*) => i64 {
    let s: Shape* = c;
    return s.area();
}

safe function viaArg(c: Circle*) => i64 {
    return areaOf(c);
}

let c = Circle { r: 4 };
Console.println(viaLet(&c));
Console.println(viaArg(&c));
