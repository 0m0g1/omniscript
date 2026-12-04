// PROBE: T03_i8_neg129
// WHAT: i8 = -129, predicted wrap to 127
// EXPECT: T03=127
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = -129;
    let v: i64 = x;
    R("T03", v);
    return 0;
}
