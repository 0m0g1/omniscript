// PROBE: K09_class_private_via_getter
// WHAT: private field set by ctor, read by public getter
// EXPECT: K09=5
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class P09 { private x: int = 0; constructor(v: int) { this.x = v; } public get() => int { return this.x; } }

function main() => int {
    let p = P09(5);
    let v: i64 = p.get();
    R("K09", v);
    return 0;
}
