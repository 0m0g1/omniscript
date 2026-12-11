// PROBE: X05_import_file_rel
// WHAT: import alias with a path relative to the .os file
// EXPECT: X05=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

module H05 = import "helper_mod.os";

function main() => int {
    let v: i64 = H05.twice(4);
    R("X05", v);
    return 0;
}
