// PROBE: I02_class_default_private
// WHAT: class field without modifier read from outside (enforced?)
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B02 { n: int = 7; }

function main() => int {
    let b: B02;
    let v: i64 = b.n;
    R("I02", v);
    return 0;
}
