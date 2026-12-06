// docs/examples/probes/closures/v2b01_plain_fn_to_closure.os
// EXPECT: 8, exit 0 (plain fn passed to a closure parameter through a thunk)
module Console = import "standard/1/Console.os";
function twice(x: int) => int { return x * 2; }
function apply(cb: closure(int) => int, v: int) => int { return cb(v); }
function main() => int {
    Console.println(apply(twice, 4));
    return 0;
}
