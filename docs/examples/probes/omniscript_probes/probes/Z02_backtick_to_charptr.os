// PROBE: Z02_backtick_to_charptr
// WHAT: backtick result assigned to a char* variable
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let p: char* = `n=${5}`;
    Console.println(p);
    return 0;
}
