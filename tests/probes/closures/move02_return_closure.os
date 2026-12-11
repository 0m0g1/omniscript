// tests/probes/closures/move02_return_closure.os
// EXPECT: 15 then 25, exit 0
// A move(a) closure can be returned from the function that made it, as long as the arena outlives the call.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeAdder(a: A.Arena*, k: int) => closure(int) => int {
    move(a) function addK(x: int) => int { return x + k; }
    return addK;
}
function main() => int {
    arena a {
        let add10: closure(int) => int = makeAdder(a, 10);
        let add20: closure(int) => int = makeAdder(a, 20);
        Console.println(add10(5));      // 15
        Console.println(add20(5));      // 25
    }
    return 0;
}
