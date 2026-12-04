// PROBE: G03_unconstrained_literals
// WHAT: control: unconstrained add2(5, 6)
// EXPECT: G03=11
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function add2<T>(a: T, b: T) => T { return a + b; }

function main() => int {
    let r = add2(5, 6);
    let v: i64 = r;
    R("G03", v);
    return 0;
}
