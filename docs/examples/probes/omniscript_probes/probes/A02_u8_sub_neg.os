// PROBE: A02_u8_sub_neg
// WHAT: u8 10 - u8 20 into int (C: -10)
// EXPECT: A02=-10
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let a: u8 = 10;
    let d: u8 = 20;
    let c: int = a - d;
    let v: i64 = c;
    R("A02", v);
    return 0;
}
