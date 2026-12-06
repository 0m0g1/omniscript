// docs/examples/probes/closures/c03_write_through.os
// EXPECT: 12, exit 0
module Console = import "standard/1/Console.os";
function main() => int {
    let k: int = 10;
    let bump = function() => int { k = k + 1; return k; };
    bump();
    bump();
    Console.println(k);
    return 0;
}
