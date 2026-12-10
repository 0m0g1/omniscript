// PROBE: pk01_dep_entry - dependency entry, dotted
// ASKS: does 'module J = import json2;' load the dependency's src/mod.os?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 21
module Console = import "standard/1/Console.os";
module J = import json2;
function main() => int {
    if (J.version() == 21) { Console.println("OK 21"); }
    return 0;
}
