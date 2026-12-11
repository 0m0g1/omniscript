// PROBE: C23c_modfn_wrapper
// WHAT: control: local wrapper around the module function (guide workaround)
// EXPECT: C23c=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

module M23c = import "probes/helper_mod.os";
function w23c(x: int) => int { return M23c.twice(x); }
function apply23c(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply23c(w23c, 4);
    let v: i64 = r;
    R("C23c", v);
    return 0;
}
