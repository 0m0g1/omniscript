// EXPECT-OUT: 1
module Console = import "standard/1/Console.os";
class Circle { public r: i64; }
function pick(c: Circle*, k: i64) => Circle* { if (k == 1) { return c; } return null; }
let c = Circle { r: 3 };
let p: Circle* = pick(&c, 0);
let one: i64 = 1;
let zero: i64 = 0;
if (p == nullptr) { Console.println(one); } else { Console.println(zero); }