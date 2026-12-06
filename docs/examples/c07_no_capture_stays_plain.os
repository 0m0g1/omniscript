// docs/examples/probes/closures/c07_no_capture_stays_plain.os
// EXPECT: 3, exit 0. With --emit-ir: add(Int32) has NO env parameter.
module Console = import "standard/1/Console.os";
function main() => int {
    let add = function(x: int) => int { return x + 1; };
    Console.println(add(2));
    return 0;
}
