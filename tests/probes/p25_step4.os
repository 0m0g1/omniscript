module Console = import "standard/1/Console.os";

class A {
    public n: int = 7;
    public constructor() { }
    public constructor(v: int) { this.n = v; }
    ~destructor() { Console.println("~A"); }
}
class B : A {
    public m: int = 5;
}
class C : A {
    public k: int = 0;
    public constructor(x: int, y: int) : A(x) { this.k = y; }
    ~destructor() { Console.println("~C"); }
}
class D : C {
    public d: int = 9;
    public constructor() : C(10, 20) { }
    ~destructor() { Console.println("~D"); }
}

function check(name: char*, got: int, want: int) => void {
    if (got == want) { Console.println(`ok   ${name}`); } else { Console.println(`FAIL ${name}: got ${got}, want ${want}`); } }

function main() => int {
    let b = B();                       // implicit chain: A defaults, A(), then B
    check("P1 base default via B", b.n, 7);
    check("P1b own default", b.m, 5);
    let c = C(3, 4);                   // explicit : A(x)
    check("P2 explicit parent arg", c.n, 3);
    check("P2b own field", c.k, 4);
    let d = D();                       // three levels, explicit at each
    check("P3 A.n via D", d.n, 10);
    check("P3b C.k via D", d.k, 20);
    check("P3c D.d", d.d, 9);
    let p: B* = new B();
    check("P4 new B", p.n, 7);
    delete p;
    return 0;                          // expected dtor output at scope end: ~D ~C ~A (d), ~C ~A (c), ~A (b)
}
