// patch/probes/iface/j04b_downcast_outside_safe.os
// Control for j04: the same downcast outside safe works (unchecked).
// EXPECT-EXIT: 0
// EXPECT-OUT: 4
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function down(s: Shape*) => i64 {
    let c = s as Circle*;
    return c.r;
}

let c = Circle { r: 4 };
let s: Shape* = &c;
Console.println(down(s));
