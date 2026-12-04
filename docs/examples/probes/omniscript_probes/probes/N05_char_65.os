// PROBE: N05_char_65
// WHAT: char = 65
// EXPECT: N05=65
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: char = 65;
    let v: i64 = c;
    R("N05", v);
    return 0;
}
