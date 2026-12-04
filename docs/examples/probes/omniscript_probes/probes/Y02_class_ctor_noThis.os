// PROBE: Y02_class_ctor_noThis
// WHAT: class ctor assigns the field without `this`
// EXPECT: Y02=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C02 { public n: int = 0; constructor(v: int) { n = v; } }
function main() => int {
    let c = C02(5);
    let v: i64 = c.n;
    R("Y02", v);
    return 0;
}
