// PROBE: T25_reassign_keeps_type
// WHAT: let q = 5; q = 300; (does q stay i8?)
// EXPECT: T25=300
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let q = 5;
    q = 300;
    let v: i64 = q;
    R("T25", v);
    return 0;
}
