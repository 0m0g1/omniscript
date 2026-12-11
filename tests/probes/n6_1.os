class A { public f() => int { return 1; } }
class B : A { public override f() => int { return 2; } }
// EXPECT: compile error: 'f' is marked override, but 'A.f' is not virtual
