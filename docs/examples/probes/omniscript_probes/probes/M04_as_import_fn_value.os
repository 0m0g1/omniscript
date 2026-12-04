// PROBE: M04_as_import_fn_value
// WHAT: `import ... as H` then pass `H.twice`
// EXPECT: M04=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

import "probes/helper_mod.os" as H;
function apply(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply(H.twice, 4);
    let v: i64 = r;
    R("M04", v);
    return 0;
}
