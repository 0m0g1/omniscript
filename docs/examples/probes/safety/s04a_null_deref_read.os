// PROBE: S04a - read a field through a nullptr struct pointer.
// ASKS: crash (access violation) or silent garbage? What must a null-trap replace?
module Console = import "standard/1/Console.os";

struct Pt { x: int = 5; y: int = 6; }

function main() => int {
    let p: Pt* = nullptr;
    Console.println("before deref");
    Console.flush();
    let v: int = p.x;
    Console.println(`p.x = ${v}`);
    return 0;
}
