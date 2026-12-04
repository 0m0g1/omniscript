// PROBE: M02_named_import_fn_value
// WHAT: `import { twice } from ...` then pass `twice`
// EXPECT: M02=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

import { twice } from "probes/helper_mod.os";
function apply(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply(twice, 4);
    let v: i64 = r;
    R("M02", v);
    return 0;
}
