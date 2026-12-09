// PROBE: n02 - struct promises two interfaces (header form)
// ASKS: does `struct S can A, B` parse and run?
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }
interface Named { id() => i64; }

struct Sq can Shape, Named {
    side: f64;
    area() => f64 { return this.side * this.side; }
    id() => i64 { return 7; }
}

function main() => int {
    let s: Sq;
    s.side = 2.0;
    if (s.area() == 4.0 && s.id() == 7) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
