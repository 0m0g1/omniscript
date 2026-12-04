// PROBE: M05_local_fn_value
// WHAT: control: local function passed as fn value
// EXPECT: M05=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function dbl(x: int) => int { return x * 2; }
function apply(f: fn(int) => int, x: int) => int { return f(x); }

function main() => int {
    let r: int = apply(dbl, 4);
    let v: i64 = r;
    R("M05", v);
    return 0;
}
