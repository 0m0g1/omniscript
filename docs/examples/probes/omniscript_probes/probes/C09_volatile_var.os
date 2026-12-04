// PROBE: C09_volatile_var
// WHAT: let x: volatile u32 (run)
// EXPECT: C09=8
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: volatile u32 = 7;
    x = x + 1;
    let v: i64 = x;
    R("C09", v);
    return 0;
}
