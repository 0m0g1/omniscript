// PROBE: T23_fold_i8
// WHAT: let x: i8 = 100 + 100: is the sum folded at i8 width?
// EXPECT: T23=-56
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 100 + 100;
    let v: i64 = x;
    R("T23", v);
    return 0;
}
