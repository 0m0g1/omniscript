// PROBE: Y20_include_probes_prefix
// WHAT: include "probes/helper_mod.os" (round 2 string: neither launch- nor file-relative here)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


include "probes/helper_mod.os";
function main() => int {
    let v: i64 = twice(4);
    R("Y20", v);
    return 0;
}
