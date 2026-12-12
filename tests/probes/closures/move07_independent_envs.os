// tests/probes/closures/move07_independent_envs.os
// EXPECT: 11, 22, 33, 44, 12, 23, exit 0
// Several move(a) closures from the same function, two captured values each, called interleaved: each keeps its own env.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeLinear(a: A.Arena*, m: int, c: int) => closure(int) => int {
    move(a) function lin(x: int) => int { return x * m + c; }
    return lin;
}
function main() => int {
    arena a {
        let f1: closure(int) => int = makeLinear(a, 1, 10);   // x + 10
        let f2: closure(int) => int = makeLinear(a, 2, 20);   // 2x + 20
        let f3: closure(int) => int = makeLinear(a, 3, 30);   // 3x + 30
        let f4: closure(int) => int = makeLinear(a, 4, 40);   // 4x + 40
        Console.println(f1(1));                                // 11
        Console.println(f2(1));                                // 22
        Console.println(f3(1));                                // 33
        Console.println(f4(1));                                // 44
        Console.println(f1(2));                                // 12
        Console.println(f2(2) - 1);                            // 23
    }
    return 0;
}
