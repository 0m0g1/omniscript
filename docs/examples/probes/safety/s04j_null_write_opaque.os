// PROBE: S04j - null WRITE where the compiler cannot prove the pointer is null.
// ASKS: same exit-1 "uncaught exception" as S04b, or an access violation?
module Console = import "standard/1/Console.os";

struct Pt { x: int = 5; y: int = 6; }

function main(argc: int, argv: char**) => int {
    let real: Pt = Pt { 9, 9 };
    let p: Pt* = nullptr;
    if (argc > 5) { p = &real; }
    Console.println("before write"); Console.flush();
    p.x = 42;
    Console.println("after write");
    return 0;
}
