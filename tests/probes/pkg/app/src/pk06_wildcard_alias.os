// PROBE: pk06_wildcard_alias - module X = import * from dep
// ASKS: does 'module J = import * from json2' flatten the names (dependency file declares no module)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK star
// NOTE: J. is NOT bound here: a file without a module is flattened (known limit)
module Console = import "standard/1/Console.os";
module J = import * from json2;
function main() => int {
    if (version() == 21) { Console.println("OK star"); }
    return 0;
}
