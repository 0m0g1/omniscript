// docs/examples/probes/closures/c08_recursive_capture.os
// EXPECT: 15, exit 0 (recursive call inside a capturing function)
module Console = import "standard/1/Console.os";
function main() => int {
    let step: int = 1;
    let sum = function(n: int) => int {
        if (n <= 0) { return 0; }
        return n * step + sum(n - 1);
    };
    Console.println(sum(5));
    return 0;
}
