// patch/probes/iface/j01b_return_null_keyword.os
// Same as j01 but with the keyword 'null'. The syntax guide says 'null' is only for T? and
// 'let p: T* = null' is an error, so a compile error here is the EXPECTED guide behaviour.
// The v32 patch handles NullExpression, so a pass is also possible. Record whichever happens.
// EXPECT-EXIT: 0
// EXPECT-OUT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function pick(c: Circle*, ok: i64) => Shape* {
    if (ok == 1) { return c; }
    return null;
}

let c = Circle { r: 3 };
let b: Shape* = pick(&c, 0);
let one: i64 = 1;
let zero: i64 = 0;
if (b == nullptr) { Console.println(one); } else { Console.println(zero); }
