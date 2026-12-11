// PROBE: S04i - null READ where the compiler cannot prove the pointer is null (S04a was constant-folded to 0).
// ASKS: real crash, throw, or silent value? (argc is 1 when run without extra args, so p stays nullptr.)
module Console = import "standard/1/Console.os";

struct Pt { x: int = 5; y: int = 6; }

function main(argc: int, argv: char**) => int {
    let real: Pt = Pt { 9, 9 };
    let p: Pt* = nullptr;
    if (argc > 5) { p = &real; }
    Console.println("before read"); Console.flush();
    let v: int = p.x;
    Console.println(`p.x = ${v}`);
    return 0;
}
