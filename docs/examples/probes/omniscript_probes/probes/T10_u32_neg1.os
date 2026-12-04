// PROBE: T10_u32_neg1
// WHAT: u32 = -1, predicted 4294967295
// EXPECT: T10=4294967295
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: u32 = -1;
    let v: i64 = x;
    R("T10", v);
    return 0;
}
