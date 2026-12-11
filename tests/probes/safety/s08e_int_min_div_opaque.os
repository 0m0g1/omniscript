// PROBE: S08e - INT_MIN / -1 with values the compiler cannot fold.
// ASKS: hardware trap (crash), wrap, or silent value?
module Console = import "standard/1/Console.os";

function main(argc: int, argv: char**) => int {
    let a: int = (0 - 2147483647) - argc;
    let b: int = 0 - argc;
    Console.println(`a = ${a}, b = ${b}`);
    Console.println("before divide"); Console.flush();
    let c: int = a / b;
    Console.println(`a / b = ${c}`);
    return 0;
}
