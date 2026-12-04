// PROBE: Y01_class_this_method
// WHAT: class method assigns and reads through `this`
// EXPECT: Y01=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}


class A01c { public n: int = 0; public set(v: int) => void { this.n = v; } public get() => int { return this.n; } }
function main() => int {
    let a: A01c;
    a.set(5);
    let v: i64 = a.get();
    R("Y01", v);
    return 0;
}
