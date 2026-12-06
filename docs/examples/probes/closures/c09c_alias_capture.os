// docs/examples/probes/closures/c09_escape_return.os
// EXPECT: compile error "cannot escape" (returning a capturing function as a value)
module Console = import "standard/1/Console.os";
function make() => int {
    let k: int = 1;
    let f = function() => int { return k; };
    let g = f;
    return g();
}
function main() => int {
    Console.println(make());
    return 0;
}
