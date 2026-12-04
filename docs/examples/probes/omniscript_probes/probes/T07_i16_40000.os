// PROBE: T07_i16_40000
// WHAT: i16 = 40000, predicted -25536
// EXPECT: T07=-25536
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i16 = 40000;
    let v: i64 = x;
    R("T07", v);
    return 0;
}
