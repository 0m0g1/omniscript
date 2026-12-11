// PROBE: pk02_dep_sub - dependency submodule, dotted
// ASKS: does 'import json2.parser' load src/parser.os of the dependency?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 7
module Console = import "standard/1/Console.os";
module P = import json2.parser;
function main() => int {
    if (P.parse() == 7) { Console.println("OK 7"); }
    return 0;
}
