// PROBE: Y12_plain_const_field
// WHAT: `const` alone on a class field
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C12 { const n: int = 5; }
function main() => int {
    let c: C12;
    let v: i64 = c.n;
    R("Y12", v);
    return 0;
}
