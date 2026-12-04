// PROBE: Y21_import_probes_prefix
// WHAT: import "probes/helper_mod.os" (same string)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


module H21 = import "probes/helper_mod.os";
function main() => int {
    let v: i64 = H21.twice(4);
    R("Y21", v);
    return 0;
}
