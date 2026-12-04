// PROBE: Y03_struct_new
// WHAT: control: `new` on a struct
// EXPECT: Y03=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


struct S03 { n: int = 7; }
function main() => int {
    let p: S03* = new S03();
    let v: i64 = p.n;
    delete p;
    R("Y03", v);
    return 0;
}
