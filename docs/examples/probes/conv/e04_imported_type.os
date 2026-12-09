// PROBE: e04 - hook on a type from an imported module
// ASKS: does `m as i64` find the hook for L.Meters? (run from the repo root; if the import path fails, adjust it to the launch dir)
module Console = import "standard/1/Console.os";
module L = import "docs/examples/probes/conv/_e04_lib.os";

function main() => int {
    let m: L.Meters;
    m.v = 42;
    let n = m as i64;
    if (n == 42) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
