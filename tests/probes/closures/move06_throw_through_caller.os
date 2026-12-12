// tests/probes/closures/move06_throw_through_caller.os
// EXPECT: "caught: nope", then 9, exit 0
// A throw out of a closure passes through an ordinary function that called it (closure passed as a parameter).
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeFail(a: A.Arena*, bad: int) => closure(int) => int {
    move(a) function f(x: int) => int {
        if (x == bad) {
            throw "nope";
        }
        return x + 3;
    }
    return f;
}
function apply(f: closure(int) => int, v: int) => int {
    return f(v);
}
function main() => int {
    arena a {
        let f: closure(int) => int = makeFail(a, 5);
        try {
            Console.println(apply(f, 5));            // throws through apply
        } catch (e: char*) {
            Console.print("caught: ");
            Console.println(e);                      // caught: nope
        }
        Console.println(apply(f, 6));                // 9
    }
    return 0;
}
