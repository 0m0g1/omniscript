// p25_step2.os - inherited method calls (P25 step 2)
// Expected today (before the step 2 patch): compile error "no method" on B/C. After: all ok.
module Console = import "standard/1/Console.os";

class A {
    public n: int = 0;
    public getN() => int { return this.n; }
    public setN(v: int) { this.n = v; }
}

class B : A {
    public m: int = 0;
    public sum() => int { return this.getN() + this.m; }   // T3: this.f() resolves to inherited method
}

class C : B { }

function check(name: char*, got: int, want: int) => void {
    if (got == want) { Console.println(`ok   ${name}`); }
    else { Console.println(`FAIL ${name}: got ${got}, want ${want}`); }
}

function readViaPtr(p: A*) => int { return p.getN(); }    // T5: needs upcast (step 3), expected FAIL until then

function main() => int {
    // T1/T2: inherited method from outside
    let b = B();
    b.setN(5);
    check("T1 b.getN() == 5", b.getN(), 5);

    // T3: inherited method via this inside derived method
    b.m = 4;
    check("T3 b.sum() == 9", b.sum(), 9);

    // T4: two levels (C : B : A), including B's own method
    let c = C();
    c.setN(7);
    check("T4a c.getN() == 7", c.getN(), 7);
    c.m = 1;
    check("T4b c.sum() == 8", c.sum(), 8);

    // T6: through a pointer
    let p: B* = new B();
    p.setN(8);
    check("T6 p.getN() == 8", p.getN(), 8);
    delete p;

    // T5: upcast B* -> A* as argument (step 3; expected FAIL/compile error until then)
    let q: B* = new B(); q.setN(3);
    check("T5 readViaPtr(q) == 3", readViaPtr(q), 3);
    delete q;

    return 0;
}