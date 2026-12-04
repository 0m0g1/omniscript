// PROBE: I01_class_public_field
// WHAT: control: class with `public n` read on the class itself
// EXPECT: I01=7
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class B01 { public n: int = 7; }

function main() => int {
    let b: B01;
    let v: i64 = b.n;
    R("I01", v);
    return 0;
}
