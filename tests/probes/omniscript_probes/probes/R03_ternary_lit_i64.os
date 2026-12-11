// PROBE: R03_ternary_lit_i64
// WHAT: control: c ? 5 : 0 into i64
// EXPECT: R03=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


function main() => int {
    let c: bool = true;
    let v: i64 = c ? 5 : 0;
    R("R03", v);
    return 0;
}
