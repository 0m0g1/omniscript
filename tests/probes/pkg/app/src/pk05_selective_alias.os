// PROBE: pk05_selective_alias - module X = import { names } from dep
// ASKS: do both J.version() and the bare version() work after 'module J = import { version } from json2'?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK sel
module Console = import "standard/1/Console.os";
module J = import { version } from json2;
function main() => int {
    if (J.version() == 21 && version() == 21) { Console.println("OK sel"); }
    return 0;
}
