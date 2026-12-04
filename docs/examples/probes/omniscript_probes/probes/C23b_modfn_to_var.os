// PROBE: C23b_modfn_to_var
// WHAT: module-qualified function assigned to a local fn pointer
// EXPECT: C23b=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

module M23b = import "probes/helper_mod.os";

function main() => int {
    let fp: fn(int) => int = M23b.twice;
    let r: int = fp(4);
    let v: i64 = r;
    R("C23b", v);
    return 0;
}
