// PROBE: Z01_backtick_println
// WHAT: backtick string into Console.println
// EXPECT: TEXT n=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let s = `n=${5}`;
    Console.println(s);
    return 0;
}
