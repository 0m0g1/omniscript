// PROBE: U06_uncalled_undefined_var
// WHAT: uncalled fn using an undefined variable
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function u06() => int { return zzz; }

function main() => int {
    R("U06", 1);
    return 0;
}
