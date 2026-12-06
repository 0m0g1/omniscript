// docs/examples/probes/closures/v2b02_capturing_to_closure.os
// EXPECT: 15, exit 0 (capturing local function passed to a closure parameter)
module Console = import "standard/1/Console.os";
function apply(cb: closure(int) => int, v: int) => int { return cb(v); }
function main() => int {
    let k: int = 10;
    let addk = function(x: int) => int { return x + k; };
    Console.println(apply(addk, 5));
    return 0;
}
