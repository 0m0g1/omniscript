// PROBE: Y08_derived_ptr_own
// WHAT: control: virtual call through a derived-typed pointer
// EXPECT: Y08=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class V08 { public virtual f() => int { return 1; } }
class W08 : V08 { public override f() => int { return 2; } }
function main() => int {
    let w: W08;
    let p: W08* = &w;
    let v: i64 = p.f();
    R("Y08", v);
    return 0;
}
