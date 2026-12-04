// PROBE: Y07_struct_ctor_noarg_defaults
// WHAT: struct with a no-arg constructor keeps defaults
// EXPECT: Y07=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


struct S07 { n: int = 7; constructor() { } }
function main() => int {
    let s: S07;
    let v: i64 = s.n;
    R("Y07", v);
    return 0;
}
