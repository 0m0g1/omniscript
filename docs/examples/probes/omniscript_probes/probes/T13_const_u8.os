// PROBE: T13_const_u8
// WHAT: const C: u8 = 300
// EXPECT: T13=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    const C: u8 = 300;
    let v: i64 = C;
    R("T13", v);
    return 0;
}
