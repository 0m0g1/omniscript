abstract class S { public abstract area() => int; }
let s = new S();
// EXPECT: compile error: abstract class 'S'   (needs the CallStatement.cpp / new wiring if it still compiles)
