// docs/examples/probes/closures/c02_liveness.os
// EXPECT: 100, exit 0
module Console = import "standard/1/Console.os";
function main() => int {
    let k: int = 10;
    let show = function() => int { return k; };
    k = 100;
    Console.println(show());
    return 0;
}
