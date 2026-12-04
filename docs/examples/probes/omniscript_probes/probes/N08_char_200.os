// PROBE: N08_char_200
// WHAT: char = literal 200
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let c: char = 200;
    let v: i64 = c;
    R("N08", v);
    return 0;
}
