// PROBE: I08_method_public
// WHAT: `public` before a method in a struct
// EXPECT: I08=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

struct S08 { public get() => int { return 1; } }

function main() => int {
    let s: S08;
    let v: i64 = s.get();
    R("I08", v);
    return 0;
}
