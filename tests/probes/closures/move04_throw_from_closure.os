// tests/probes/closures/move04_throw_from_closure.os
// EXPECT: 5, then "too big", then 7, exit 0
// A throw from inside a returned move(a) closure is caught by the caller's try, and the closure still works afterwards.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeChecker(a: A.Arena*, limit: int) => closure(int) => int {
    move(a) function check(x: int) => int {
        if (x > limit) {
            throw "too big";
        }
        return x;
    }
    return check;
}
function main() => int {
    arena a {
        let c: closure(int) => int = makeChecker(a, 10);
        Console.println(c(5));                       // 5
        try {
            Console.println(c(50));                  // throws, nothing printed here
        } catch (e: char*) {
            Console.println(e);                      // too big
        }
        Console.println(c(7));                       // 7
    }
    return 0;
}
