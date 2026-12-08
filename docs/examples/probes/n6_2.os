class A { public virtual final f() => int { return 1; } }
class B : A { public override f() => int { return 2; } }
// EXPECT: compile error: Cannot override final method 'f'
