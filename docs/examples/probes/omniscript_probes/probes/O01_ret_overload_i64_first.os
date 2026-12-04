// PROBE: O01_ret_overload_i64_first
// WHAT: i64-returning f declared first, int-returning second; target i64
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f01() => i64 { return 2; }
function f01() => int { return 1; }

function main() => int {
    let v: i64 = f01();
    R("O01", v);
    return 0;
}
