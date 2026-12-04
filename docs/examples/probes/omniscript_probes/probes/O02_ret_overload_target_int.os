// PROBE: O02_ret_overload_target_int
// WHAT: int-returning f first, i64 second; target type int
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f02() => int { return 1; }
function f02() => i64 { return 2; }

function main() => int {
    let x: int = f02();
    let v: i64 = x;
    R("O02", v);
    return 0;
}
