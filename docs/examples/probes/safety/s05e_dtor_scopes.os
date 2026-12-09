// PROBE: destructor timing for blocks, typed let, arena blocks, return/continue (verifies patches P4 + P5)
// ASKS: does each object get destroyed exactly once, at the end of ITS block (arena end for arena blocks)?
// EXPECT-OUT: see s05e_expected.txt (compare the whole output)
module Console = import "standard/1/Console.os";

class Res {
    id: int = 0;
    constructor(i: int) { this.id = i; }
    ~destructor() { Console.println(`dtor ${this.id}`); }
}

class Cases {
    // A: bare block, inferred let
    public static a() {
        { let s = Res(1); Console.println(`in A`); }
        Console.println(`after A`);
    }
    // B: bare block, typed let from a constructor call (was destroyed TWICE)
    public static b() {
        { let s: Res = Res(2); Console.println(`in B`); }
        Console.println(`after B`);
    }
    // C: arena block, stack local, inferred let (was destroyed at function end)
    public static c() {
        arena ar { let s = Res(3); Console.println(`in C`); }
        Console.println(`after C`);
    }
    // D: arena block, typed let
    public static d() {
        arena ar { let s: Res = Res(4); Console.println(`in D`); }
        Console.println(`after D`);
    }
    // E: arena block, object allocated with new(ar) (destroyed by the arena)
    public static e() {
        arena ar { let p = new(ar) Res(5); Console.println(`in E`); }
        Console.println(`after E`);
    }
    // F: heap new + delete
    public static f() {
        let p = new Res(6);
        delete p;
        Console.println(`after F`);
    }
    // G: return inside an arena block must still destroy the arena's objects
    public static g() => int {
        arena ar { let p = new(ar) Res(7); Console.println(`in G`); return 1; }
        return 0;
    }
    // H: continue inside an arena block inside a loop: destroyed on every iteration
    public static h() {
        let i = 0;
        while (i < 2) {
            arena ar {
                let p = new(ar) Res(8);
                i = i + 1;
                Console.println(`iter ${i}`);
                if (i == 1) { continue; }
            }
        }
        Console.println(`after H`);
    }
}

Cases.a();
Cases.b();
Cases.c();
Cases.d();
Cases.e();
Cases.f();
let r = Cases.g();
Console.println(`after G ${r}`);
Cases.h();
