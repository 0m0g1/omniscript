// docs/examples/probes/closures/v2a01_closure_param_and_local.os
// EXPECT: 7, exit 0 (closure type parses, resolves and lowers as a param and as a local; nothing calls it yet)
module Console = import "standard/1/Console.os";
function takes(cb: closure(int) => int) => int { return 7; }
function main() => int {
    let c: closure(int) => int;
    Console.println(7);
    return 0;
}
