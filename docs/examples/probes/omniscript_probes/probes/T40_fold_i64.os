// PROBE: T40_fold_i64
// WHAT: let big: i64 = 3000000000 + 1 (folded at int width?)
// EXPECT: T40=3000000001
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let big: i64 = 3000000000 + 1;
    R("T40", big);
    return 0;
}
