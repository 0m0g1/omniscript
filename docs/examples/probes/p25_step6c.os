module Console = import "standard/1/Console.os";
class A { public x: int = 5; public virtual f() => int { return 1; } }
class B : A { public y: int = 7; public override f() => int { return 2; } }
abstract class S { public k: int = 3; public abstract area() => int; }
class Sq : S { public side: int = 6; public override area() => int { return 4; } }
class P { public n: int = 1; public g() => int { return this.n; } }
let a = new A();
let b = new B();
let q = new Sq();
let p = new P();
Console.println(`${a.x} ${a.f()}`);
Console.println(`${b.x} ${b.y} ${b.f()}`);
b.x = 10;
b.y = 20;
Console.println(`${b.x} ${b.y}`);
Console.println(`${q.k} ${q.side} ${q.area()}`);
q.k = 9;
q.side = 8;
Console.println(`${q.k} ${q.side}`);
Console.println(`${p.n} ${p.g()}`);
// EXPECT:
// 5 1
// 5 7 2
// 10 20
// 3 6 4
// 9 8
// 1 1
