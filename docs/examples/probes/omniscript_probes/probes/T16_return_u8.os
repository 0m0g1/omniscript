// PROBE: T16_return_u8
// WHAT: return 300 from a u8 function
// EXPECT: T16=44
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function r16() => u8 { return 300; }

function main() => int {
    let x: u8 = r16();
    let v: i64 = x;
    R("T16", v);
    return 0;
}
