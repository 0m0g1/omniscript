// PROBE: C23_modfn_as_arg
// WHAT: module-qualified function passed as an fn argument
// EXPECT: C23a=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

module M23 = import "probes/helper_mod.os";
function apply23(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply23(M23.twice, 4);
    let v: i64 = r;
    R("C23a", v);
    return 0;
}
