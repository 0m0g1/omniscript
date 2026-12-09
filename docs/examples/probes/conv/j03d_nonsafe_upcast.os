// patch/probes/iface/j03d_nonsafe_upcast.os
// Control: j03 without 'safe'. Expected to behave like g02/h01 (prints 16, 16).
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function areaOf(s: Shape*) => i64 { return s.area(); }

function viaLet(c: Circle*) => i64 {
    let s: Shape* = c;
    return s.area();
}

function viaArg(c: Circle*) => i64 {
    return areaOf(c);
}

let c = Circle { r: 4 };
Console.println(viaLet(&c));
Console.println(viaArg(&c));
