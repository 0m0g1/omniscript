// docs/examples/probes/closures/v2a03_fn_unchanged.os
// EXPECT: 8, exit 0 (fn types and a variable named closure are unaffected)
module Console = import "standard/1/Console.os";
function twice(x: int) => int { return x * 2; }
function apply(cb: fn(int) => int, v: int) => int { return cb(v); }
function main() => int {
    let closure: int = 3;
    Console.println(apply(twice, 4));
    return 0;
}
