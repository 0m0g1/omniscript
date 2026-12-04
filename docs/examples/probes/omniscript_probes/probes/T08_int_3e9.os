// PROBE: T08_int_3e9
// WHAT: int = 3000000000 (beyond i32), predicted -1294967296
// EXPECT: T08=-1294967296
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: int = 3000000000;
    let v: i64 = x;
    R("T08", v);
    return 0;
}
