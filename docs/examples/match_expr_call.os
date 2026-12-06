// EXPECT: a user function named match is still an ordinary call (no '{' right after its ')'):
// 6
// 9
module Console = import "standard/1/Console.os";

function match(x: int) => int { return x * 2; }

function main() => int {
    let q: int = match(3);
    Console.println(q);
    if (match(4) == 8) { Console.println(9); }
    return 0;
}
