// PROBE: pk07_optional_semicolons - semicolons optional after import statements
// ASKS: do import statements parse without ';' at a line end?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK nosemi
module Console = import "standard/1/Console.os";
module J = import json2
module P = import json2.parser
module H = import "helpers"
function main() => int {
    if (J.version() + P.parse() + H.help() == 33) { Console.println("OK nosemi"); }
    return 0;
}
