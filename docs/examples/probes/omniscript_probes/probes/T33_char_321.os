// PROBE: T33_char_321
// WHAT: char = 321, predicted 8-bit wrap to 65
// EXPECT: T33=65
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: char = 321;
    let v: i64 = c;
    R("T33", v);
    return 0;
}
