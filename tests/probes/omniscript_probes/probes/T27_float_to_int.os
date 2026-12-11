// PROBE: T27_float_to_int
// WHAT: let i: int = 3.7 (implicit float->int; not in guide's implicit list)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let i: int = 3.7;
    let v: i64 = i;
    R("T27", v);
    return 0;
}
