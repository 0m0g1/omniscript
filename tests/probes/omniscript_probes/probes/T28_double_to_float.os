// PROBE: T28_double_to_float
// WHAT: float = double variable (implicit narrowing)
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
    let d: double = 16777217.0;
    let f: float = d;
    let back: double = f;
    let v: i64 = back as i64;
    R("T28", v);
    return 0;
}
