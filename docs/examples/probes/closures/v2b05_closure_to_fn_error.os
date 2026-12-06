// docs/examples/probes/closures/v2b05_closure_to_fn_error.os
// EXPECT: exit 1, a compile error (closure -> fn is not allowed), no crash
module Console = import "standard/1/Console.os";
function useFn(cb: fn(int) => int) => int { return cb(1); }
function g(cb: closure(int) => int) => int { return useFn(cb); }
function main() => int {
    return 0;
}
