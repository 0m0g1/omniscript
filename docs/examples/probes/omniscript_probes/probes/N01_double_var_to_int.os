// PROBE: N01_double_var_to_int
// WHAT: double variable -> int (literal 3.7 was an error)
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
    let d: double = 3.7;
    let i: int = d;
    let v: i64 = i;
    R("N01", v);
    return 0;
}
