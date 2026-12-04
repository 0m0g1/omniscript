// PROBE: C07_return_only_overload
// WHAT: two functions differing only by return type
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f07() => int { return 1; }
function f07() => i64 { return 2; }

function main() => int {
    let v: i64 = f07();
    R("C07", v);
    return 0;
}
