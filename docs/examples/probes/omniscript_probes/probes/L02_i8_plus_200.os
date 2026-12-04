// PROBE: L02_i8_plus_200
// WHAT: i8 100 + literal 200 into int
// EXPECT: L02=300
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let a: i8 = 100;
    let c: int = a + 200;
    let v: i64 = c;
    R("L02", v);
    return 0;
}
