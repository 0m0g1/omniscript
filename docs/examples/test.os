module Console = import "standard/1/Console.os";

abstract class S { public abstract f() => int; }
class P { private constructor() { } public static make() => P { return P(); } }
abstract class Q { public abstract g() => int; }
class R : Q { public static g() => int { return 1; } }

// A: let a = S();            expect: abstract error
// B: let b: S* = new S();    expect: abstract error
// C: let c: S;               expect: abstract error
// D: let p = P();            expect: private constructor error
// E: let q: P* = new P();    expect: private constructor error
// (R above must give: "does not implement abstract method 'g'")

function main() => int { return 0; }