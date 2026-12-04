// PROBE: X01_include_launch_rel
// WHAT: include with a launch-dir-relative path to the helper
// EXPECT: X01=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

include "@PROBES@/helper_mod.os";

function main() => int {
    let v: i64 = twice(4);
    R("X01", v);
    return 0;
}
