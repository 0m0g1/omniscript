// PROBE: U04_uncalled_generic_error
// WHAT: uncalled generic fn with a type error in its body (lazy instantiation)
// EXPECT: U04=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function g04<T>(v: T) => T { let x: int = "s"; return v; }

function main() => int {
    R("U04", 1);
    return 0;
}
