// PROBE: N02_float_var_to_int
// WHAT: float variable -> int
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
    let f: float = 3.9;
    let i: int = f;
    let v: i64 = i;
    R("N02", v);
    return 0;
}
