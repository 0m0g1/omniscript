// patch/probes/iface/j02_return_in_loop.os
// Implicit upcast in a return that sits inside a for-loop body (inside an if), nullptr after the loop.
// EXPECT-EXIT: 0
// EXPECT-OUT: 9
// EXPECT-OUT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function find(c: Circle*, n: int) => Shape* {
    for (let i: int = 0; i < 5; i = i + 1) {
        if (i == n) { return c; }
    }
    return nullptr;
}

let c = Circle { r: 3 };
let hit: Shape* = find(&c, 2);
let miss: Shape* = find(&c, 9);
Console.println(hit.area());
let one: i64 = 1;
let zero: i64 = 0;
if (miss == nullptr) { Console.println(one); } else { Console.println(zero); }
