// PROBE: T26_ternary_i8
// WHAT: i8 = c ? 200 : 1
// EXPECT: T26=-56
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: bool = true;
    let x: i8 = c ? 200 : 1;
    let v: i64 = x;
    R("T26", v);
    return 0;
}
