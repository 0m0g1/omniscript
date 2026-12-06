// docs/examples/probes/closures/v2a02_closure_type_name.os
// EXPECT: exit 1 and an error that spells the type as closure(int) => int (not fn)
module Console = import "standard/1/Console.os";
function main() => int {
    let c: closure(int) => int = 5;
    return 0;
}
