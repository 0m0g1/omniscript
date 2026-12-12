// tests/probes/closures/move05_try_inside_closure.os
// EXPECT: 105, then -1, then 110, exit 0
// A try/catch written inside a returned move(a) closure body, with a captured value (k) used on both paths.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeSafe(a: A.Arena*, k: int) => closure(int) => int {
    move(a) function safe(x: int) => int {
        let r: int = 0;
        try {
            if (x < 0) {
                throw "neg";
            }
            r = x + k;
        } catch (e: char*) {
            r = -1;
        }
        return r;
    }
    return safe;
}
function main() => int {
    arena a {
        let s: closure(int) => int = makeSafe(a, 100);
        Console.println(s(5));                       // 105
        Console.println(s(-3));                      // -1
        Console.println(s(10));                      // 110
    }
    return 0;
}
