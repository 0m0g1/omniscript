// PROBE: p_super - super.method() calls the base version, without virtual dispatch
// EXPECT-EXIT: 0
// EXPECT-OUT: 111
// EXPECT-OUT: B.show
module Console = import "standard/1/Console.os";
class A { public n: int = 5; public virtual f() => int { return 1; } public g(x: int) => int { return x + this.n; }
  public virtual show() { Console.println("A.show"); } }
class B : A { public override f() => int { return super.f() + 10; }
  public override show() { super.show(); Console.println("B.show"); }
  public both() => int { let y = super.g(2); return y + super.n; } }
class C : B { public override f() => int { return super.f() + 100; } }
function main() => int {
  let c = C(); let p: A* = &c;
  Console.println(p.f());
  Console.println(c.both());
  p.show();
  return 0; }
