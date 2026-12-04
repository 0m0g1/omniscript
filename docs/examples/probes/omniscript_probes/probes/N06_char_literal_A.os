// PROBE: N06_char_literal_A
// WHAT: char = 'A'
// EXPECT: N06=65
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: char = 'A';
    let v: i64 = c;
    R("N06", v);
    return 0;
}
