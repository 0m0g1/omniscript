// PROBE: K13_class_delete_ctor
// WHAT: `constructor() = delete;` then default-construct (should be an error)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

class D13 { constructor() = delete; }

function main() => int {
    let d: D13;
    R("K13", 0);
    return 0;
}
