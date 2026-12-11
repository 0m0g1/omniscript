// PROBE: S04d - call a method that reads this.x through a nullptr object pointer.
module Console = import "standard/1/Console.os";

struct Pt {
    x: int = 5;
    show() => void { Console.println(`x = ${this.x}`); }
}

function main() => int {
    let p: Pt* = nullptr;
    Console.println("before call");
    Console.flush();
    p.show();
    Console.println("after call");
    return 0;
}
