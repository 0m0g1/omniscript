// patch/probes/iface/j02b_return_in_while.os
// Same as j02 with a while loop, to cover the other loop form.
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function first(c: Circle*) => Shape* {
    let i: int = 0;
    while (i < 10) {
        i = i + 1;
        if (i == 3) { return c; }
    }
    return nullptr;
}

let c = Circle { r: 4 };
let s: Shape* = first(&c);
Console.println(s.area());
