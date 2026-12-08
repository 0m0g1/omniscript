// P25 step 1 probes: field layout + inherited field access (BUG-010). Each line prints ok / FAIL.
// Expected output: all "ok". Compile errors expected only for the two lines marked [ERR] (uncomment one at a time).
module Console = import "standard/1/Console.os";

class A {
    public n: int = 7;
    public m: int = 2;
}

class B : A {
    public k: int = 3;
    constructor() { this.n = 10; this.k = 4; }      // inherited field written through `this`
    sum() => int { return this.n + this.m + this.k; } // inherited reads inside a method (m keeps A's default only after step 4)
}

class D2 : A {                      // no user constructor: a positional literal sets own fields, the empty default ctor changes nothing
    public k: int = 3;
}

class C : B {
    public z: int = 5;
    constructor() { this.n = 100; this.k = 40; this.z = 50; }   // two levels up
}

function check(name: char*, cond: bool) => void {
    if (cond) { Console.println(name); } else { Console.println("FAIL"); }
}

function main() => int {
    // S1: direct field of a derived class
    let b = B();
    check("S1 own field k == 4", b.k == 4);

    // S2: inherited field read / write from outside
    check("S2 inherited n == 10 (set in ctor)", b.n == 10);
    b.n = 11;
    check("S2b inherited write", b.n == 11);

    // S3: two levels
    let c = C();
    check("S3 n == 100", c.n == 100);
    check("S3b k == 40", c.k == 40);
    check("S3c z == 50", c.z == 50);
    c.n = 101;
    check("S3d write two levels up", c.n == 101);

    // S4: through a pointer
    let p: B* = new B();
    p.n = 5;
    check("S4 inherited via pointer", p.n == 5);
    delete p;

    // S5: base class alone is unchanged
    let a = A();
    check("S5 A.n default 7", a.n == 7);

    // S6: positional literal of own fields only (the embedded base is skipped)
    let d2 = D2 { 9 };
    check("S6 positional literal hits k", d2.k == 9);

    // S6b: B has a user constructor; createStructInstance stores the literal fields and THEN runs it (existing behaviour),
    // so `this.k = 4` in B's constructor wins over the literal 9.
    let b2 = B { 9 };
    check("S6b literal then ctor body runs, k == 4", b2.k == 4);

    // S7: base fields keep their declared defaults when constructing B   <-- EXPECTED TO FAIL UNTIL STEP 4
    check("S7 inherited default m == 2 (step 4)", b.m == 2);

    return 0;
}

// [ERR] class D : A, B { }          -> "only single inheritance is supported"
// [ERR] struct S { } class E : S { } -> "cannot inherit from 'S': it is not a class"
// [ERR] class F : Missing { }       -> "Base class 'Missing' ... was not found"
// [ERR] let x = B { n: 1 };         -> "Field 'n' of 'B' is inherited from 'A' and cannot be set in a literal yet"
