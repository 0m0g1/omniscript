// PROBE: T24_infer_literal
// WHAT: let y = 200; y + 100 (is y an int?)
// EXPECT: T24=300
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let y = 200;
    let z = y + 100;
    let v: i64 = z;
    R("T24", v);
    return 0;
}
