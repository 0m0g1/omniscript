// PROBE: X03_include_dot_rel
// WHAT: include with ./ relative path
// EXPECT: X03=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

include "./helper_mod.os";

function main() => int {
    let v: i64 = twice(4);
    R("X03", v);
    return 0;
}
