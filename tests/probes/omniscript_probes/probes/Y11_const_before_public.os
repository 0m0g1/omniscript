// PROBE: Y11_const_before_public
// WHAT: `const public` ordering on a class field
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C11 { const public n: int = 5; }
function main() => int {
    let c: C11;
    let v: i64 = c.n;
    R("Y11", v);
    return 0;
}
