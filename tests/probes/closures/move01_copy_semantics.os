// tests/probes/closures/move01_copy_semantics.os
// EXPECT: 15 then 15, exit 0
// `move(a)` copies k into the arena when the declaration runs: changing k afterwards is not seen by the closure.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function main() => int {
    arena a {
        let k: int = 10;
        move(a) function addK(x: int) => int { return x + k; }
        k = 99;
        let c: closure(int) => int = addK;
        Console.println(c(5));          // 15, not 104
        Console.println(addK(5));       // 15, a direct call uses the copy too
    }
    return 0;
}
