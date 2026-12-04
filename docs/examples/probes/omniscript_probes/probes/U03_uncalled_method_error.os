// PROBE: U03_uncalled_method_error
// WHAT: uncalled method with a type error
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S03 { f() => int { let x: int = "s"; return x; } }

function main() => int {
    let s: S03;
    R("U03", 1);
    return 0;
}
