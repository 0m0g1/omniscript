// docs/examples/probes/closures/v2b03_write_through_param.os
// EXPECT: 7, exit 0 (the callee mutates the creator variable through the closure)
module Console = import "standard/1/Console.os";
function apply(cb: closure(int) => int, v: int) => int { return cb(v); }
function main() => int {
    let n: int = 0;
    let inc = function(x: int) => int { n = n + x; return n; };
    apply(inc, 3);
    apply(inc, 4);
    Console.println(n);
    return 0;
}
