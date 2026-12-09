// PROBE: S05d - when do destructors run, and how many times? (S05a: they ran AFTER the arena block, the stack one TWICE.)
// ASKS: separate bare-block / arena / typed-let / inferred-let / heap cases. Read the order of the "dtor" lines against the markers.
module Console = import "standard/1/Console.os";

struct Res {
    name: char*;
    constructor(n: char*) { this.name = n; }
    ~destructor() { Console.println(`    dtor ${this.name}`); }
}

function main() => int {
    Console.println("A: bare block, inferred let");
    { let s = Res("A"); Console.println("    in A"); }
    Console.println("B: bare block, typed let");
    { let s: Res = Res("B"); Console.println("    in B"); }
    Console.println("C: arena, inferred stack let");
    arena c { let s = Res("C"); Console.println("    in C"); }
    Console.println("D: arena, typed stack let");
    arena d { let s: Res = Res("D"); Console.println("    in D"); }
    Console.println("E: arena, new(e) only");
    arena e { let n: Res* = new(e) Res("E"); Console.println("    in E"); }
    Console.println("F: heap new + delete");
    let h: Res* = new Res("F");
    delete h;
    Console.println("end of main");
    return 0;
}
