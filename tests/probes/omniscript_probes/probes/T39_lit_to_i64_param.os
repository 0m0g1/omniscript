// PROBE: T39_lit_to_i64_param
// WHAT: literal 3000000000 passed to an i64 parameter
// EXPECT: T39=3000000000
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function id39(a: i64) => i64 { return a; }

function main() => int {
    let v: i64 = id39(3000000000);
    R("T39", v);
    return 0;
}
