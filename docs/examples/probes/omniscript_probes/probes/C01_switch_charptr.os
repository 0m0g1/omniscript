// PROBE: C01_switch_charptr
// WHAT: switch on char* with string case labels ([?] in guide)
// EXPECT: C01=2
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function main() => int {
    let s: char* = "b";
    let res: int = 0;
    switch (s) { case "a": res = 1; break; case "b": res = 2; break; default: res = 9; }
    let v: i64 = res;
    R("C01", v);
    return 0;
}
