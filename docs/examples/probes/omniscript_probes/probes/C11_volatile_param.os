// PROBE: C11_volatile_param
// WHAT: volatile on a non-pointer parameter (guide: type error)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function f11(x: volatile u32) => void { }

function main() => int {
    f11(1);
    R("C11", 0);
    return 0;
}
