// PROBE: U05_uncalled_wrong_argc
// WHAT: uncalled fn calling a defined fn with the wrong arg count
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function one05(a: int) => int { return a; }
function u05() => int { return one05(1, 2); }

function main() => int {
    R("U05", 1);
    return 0;
}
