// PROBE: U02_uncalled_valid
// WHAT: control: uncalled valid fn
// EXPECT: U02=1
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

function u02() => int { return 1; }

function main() => int {
    R("U02", 1);
    return 0;
}
