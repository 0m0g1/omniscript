// docs/examples/probes/closures/c05_captured_param.os
// EXPECT: 17, exit 0
module Console = import "standard/1/Console.os";
function outer(n: int) => int {
    let add = function(x: int) => int { return n + x; };
    return add(10);
}
function main() => int {
    Console.println(outer(7));
    return 0;
}
