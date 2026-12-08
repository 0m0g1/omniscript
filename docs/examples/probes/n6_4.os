abstract class S { public abstract area() => int; }
class Sq : S { public foo() => int { return 1; } }
// EXPECT: compile error: does not implement abstract method 'area'
