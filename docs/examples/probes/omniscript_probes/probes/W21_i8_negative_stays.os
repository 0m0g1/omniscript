// PROBE: W21_i8_negative_stays
// WHAT: control: i8 -56 -> i64 must stay -56 after any fix
// EXPECT: W21=-56
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = -56;
    let v: i64 = x;
    R("W21", v);
    return 0;
}
