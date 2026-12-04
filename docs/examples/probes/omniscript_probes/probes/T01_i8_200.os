// PROBE: T01_i8_200
// WHAT: let x: i8 = 200 (guide: silently -56)
// EXPECT: T01=-56
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let x: i8 = 200;
    let v: i64 = x;
    R("T01", v);
    return 0;
}
