// PROBE: S04b - write a field through a nullptr struct pointer.
module Console = import "standard/1/Console.os";

struct Pt { x: int = 5; y: int = 6; }

function main() => int {
    let p: Pt* = nullptr;
    Console.println("before write");
    Console.flush();
    p.x = 42;
    Console.println("after write");
    return 0;
}
