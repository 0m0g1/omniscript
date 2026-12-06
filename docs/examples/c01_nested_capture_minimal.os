// docs/examples/probes/closures/c01_nested_capture_minimal.os
// EXPECT: 11, exit 0
module Console = import "standard/1/Console.os";
function outer() => int {
    let base: int = 10;
    let inner = function() => int { return base + 1; };
    return inner();
}
function main() => int {
    let r: int = outer();
    Console.println(r);
    return 0;
}
