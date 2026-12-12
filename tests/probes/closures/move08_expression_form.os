// tests/probes/closures/move08_expression_form.os
// EXPECT: 15, 25, 7, exit 0
// `move(a) function(...) => R { ... }` as an expression: in a typed let, returned through the local, and with an inferred let.
module Console = import "standard/1/Console.os";
module A = import "standard/1/Arena.os";
function makeAdder(a: A.Arena*, k: int) => closure(int) => int {
    let f: closure(int) => int = move(a) function(x: int) => int { return x + k; };
    return f;
}
function main() => int {
    arena a {
        let add10: closure(int) => int = makeAdder(a, 10);
        let add20: closure(int) => int = makeAdder(a, 20);
        Console.println(add10(5));                   // 15
        Console.println(add20(5));                   // 25
        let base: int = 4;
        let g = move(a) function(x: int) => int { return x + base; };
        base = 100;                                  // the copy is not affected
        Console.println(g(3));                       // 7
    }
    return 0;
}
