// docs/examples/probes/closures/c04_two_captures.os
// EXPECT: 35, exit 0
module Console = import "standard/1/Console.os";
function main() => int {
    let a: int = 10;
    let b: int = 20;
    let f = function(x: int) => int { return a + b + x; };
    Console.println(f(5));
    return 0;
}
