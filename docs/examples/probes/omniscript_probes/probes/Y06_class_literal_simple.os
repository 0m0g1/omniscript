// PROBE: Y06_class_literal_simple
// WHAT: class literal with every field set
// EXPECT: Y06=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class C06 { public n: int = 7; }
function main() => int {
    let c = C06 { n: 1 };
    let v: i64 = c.n;
    R("Y06", v);
    return 0;
}
