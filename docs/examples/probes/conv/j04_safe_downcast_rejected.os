// patch/probes/iface/j04_safe_downcast_rejected.os
// Downcast Shape* to Circle* inside safe must be a compile error.
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

safe function down(s: Shape*) => i64 {
    let c = s as Circle*;
    return c.r;
}

let c = Circle { r: 4 };
let s: Shape* = &c;
Console.println(down(s));
