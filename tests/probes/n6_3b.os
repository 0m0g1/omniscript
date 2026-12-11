abstract class S { public abstract area() => int; }
let s = S { };
// EXPECT: compile error: abstract class 'S'
