// PROBE: f02 - two types behind one interface, free-form `T can I;` for the struct
// ASKS: do two different itables dispatch to the right type through the same Shape*?
// EXPECT-EXIT: 0
// EXPECT-OUT: 16
// EXPECT-OUT: 12
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

struct Sq { s: i64; area() => i64 { return this.s * this.s; } }
Sq can Shape;

struct Rect { w: i64; h: i64; area() => i64 { return this.w * this.h; } }
Rect can Shape;

function main() => int {
    let a: Sq = Sq { s: 4 };
    let b: Rect = Rect { w: 3, h: 4 };
    let p: Shape* = (&a) as Shape*;
    let q: Shape* = (&b) as Shape*;
    Console.println(p.area());
    Console.println(q.area());
    return 0;
}
