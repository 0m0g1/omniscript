// p25_step3.os - upcasts D* -> B* (pointer cases only)
module Console = import "standard/1/Console.os";

class A {
    public n: int = 0;
    public getN() => int { return this.n; }
    public setN(v: int) { this.n = v; }
}
class B : A {
    public m: int = 0;
}
class C : B { }

function check(name: char*, got: int, want: int) => void {
    if (got == want) { Console.println(`ok   ${name}`); }
    else { Console.println(`FAIL ${name}: got ${got}, want ${want}`); }
}

function asA(p: A*) => A* { return p; }
function mkC() => A* { let c: C* = new C(); c.setN(6); return c; }

function main() => int {
    let b: B* = new B();
    b.setN(2);

    let a1: A* = b;
    check("U1 let init", a1.getN(), 2);

    let a2: A* = nullptr;
    a2 = b;
    check("U2 assign", a2.getN(), 2);

    let c: C* = new C();
    c.setN(4);
    let a3: A* = c;
    check("U3 two levels", a3.getN(), 4);
    let b2: B* = c;
    check("U3b C* to B*", b2.getN(), 4);

    check("U4 arg + return", asA(b).getN(), 2);

    let r: A* = mkC();
    check("U5 return upcast", r.getN(), 6);

    a1.setN(9);
    check("U6 alias", b.n, 9);

    delete b;
    delete c;
    delete r;
    return 0;
}