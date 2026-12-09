// PROBE: m04 - a method inherited from the base class satisfies the interface
// ASKS: no error, runs?
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
class Base { public area() => f64 { return 2.0; } }
class D : Base can Shape { }

function main() => int {
    let d = D();
    if (d.area() == 2.0) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
