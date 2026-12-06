module Console = import "standard/1/Console.os";
// All of this must still COMPILE and print: 1 / 2 / 1 / 5 / 6 / a / b / 3
// (shadowing in inner scopes, a reused name in sibling scopes, loop variables, catch variables)
function f(n: int) => int {
    let x: int = 1;
    Console.println(x);
    if (true) { let x: int = 2; Console.println(x); }
    Console.println(x);
    for (let i: int = 5; i < 7; i = i + 1) { Console.println(i); }
    for (let i: int = 0; i < 1; i = i + 1) { }
    try { throw "a"; } catch (e: char*) { Console.println(e); }
    try { throw "b"; } catch (e: char*) { Console.println(e); }
    return n;
}
function main() => int {
    Console.println(f(3));
    return 0;
}
