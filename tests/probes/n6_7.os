class A { public virtual f(a: int) => int { return a; } }
class B : A { public override f() => int { return 2; } }
// EXPECT: compile error: marked override, but no base class of 'B' declares a virtual method 'f' taking 0 parameter(s)
