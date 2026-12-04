// PROBE: C24_nested_capture
// WHAT: nested fn capturing a local (known open gap, closures in progress)
// EXPECT: ERROR
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function outer24() => int {
    let base: int = 10;
    function inner(x: int) => int { return x + base; }
    return inner(1);
}

function main() => int {
    let v: i64 = outer24();
    R("C24", v);
    return 0;
}
