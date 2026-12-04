// PROBE: X04_import_launch_rel
// WHAT: import alias with a launch-dir-relative path
// EXPECT: X04=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

module H04 = import "@PROBES@/helper_mod.os";

function main() => int {
    let v: i64 = H04.twice(4);
    R("X04", v);
    return 0;
}
