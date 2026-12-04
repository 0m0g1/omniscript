// PROBE: M01_include_fn_value
// WHAT: include form: pass `twice` (unqualified) as fn value
// EXPECT: M01=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

include "probes/helper_mod.os";
function apply(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply(twice, 4);
    let v: i64 = r;
    R("M01", v);
    return 0;
}
