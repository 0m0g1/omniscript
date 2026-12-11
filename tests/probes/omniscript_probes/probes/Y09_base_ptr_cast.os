// PROBE: Y09_base_ptr_cast
// WHAT: derived* cast to base*: `&w as V09*`
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class V09 { public virtual f() => int { return 1; } }
class W09 : V09 { public override f() => int { return 2; } }
function main() => int {
    let w: W09;
    let p: V09* = &w as V09*;
    let v: i64 = p.f();
    R("Y09", v);
    return 0;
}
