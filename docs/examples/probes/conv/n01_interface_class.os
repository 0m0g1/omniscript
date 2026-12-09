// PROBE: n01 - interface declared, class promises it (header form)
// ASKS: does `interface` + `class C can I` parse and run? (no conformance check yet)
module Console = import "standard/1/Console.os";

interface Shape { area() => f64; }

class Circle can Shape {
    public area() => f64 { return 3.0; }
}

function main() => int {
    let c = Circle();
    if (c.area() == 3.0) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
