// patch/probes/iface/j03g_arg_from_parameter.os
// Only the call-argument path with a Circle* parameter forwarded to a Shape* parameter (no let).
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function areaOf(s: Shape*) => i64 { return s.area(); }

function viaArg(c: Circle*) => i64 {
    return areaOf(c);
}

let c = Circle { r: 4 };
Console.println(viaArg(&c));
