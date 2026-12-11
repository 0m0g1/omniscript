// PROBE: K11_class_override
// WHAT: `virtual` + `override`, call on the derived object
// EXPECT: K11=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class V11 { public virtual f() => int { return 1; } }
class W11 : V11 { public override f() => int { return 2; } }

function main() => int {
    let w: W11;
    let v: i64 = w.f();
    R("K11", v);
    return 0;
}
