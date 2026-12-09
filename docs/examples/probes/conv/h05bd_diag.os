// PROBE: h05bd - h05b plus a deliberate error
// ASKS: print the compiler diagnostics (compile stops on purpose)
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";

interface Shape { area() => i64; }

class Circle can Shape {
    public r: i64;
    public area() => i64 { return this.r * this.r * 3; }
}

class Plain {
    public r: i64;
}

function main() => int {
    let n: Shape* = nullptr;
    if (n == nullptr) { Console.println(2); }
    return 0;
}

function zz_force_error() => void {
    let p: Plain = Plain { r: 1 };
    let q: Shape* = &p;
}
