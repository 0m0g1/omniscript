// patch/probes/iface/j01c_return_nullptr_minimal.os
// Smallest case for 'return nullptr;' from a Shape* function. j02 gave '== nullptr' false and j01 printed nothing.
// EXPECT-EXIT: 0
// EXPECT-OUT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r; }
}

function none() => Shape* { return nullptr; }

let n: Shape* = none();
let one: i64 = 1;
let zero: i64 = 0;
if (n == nullptr) { Console.println(one); } else { Console.println(zero); }
