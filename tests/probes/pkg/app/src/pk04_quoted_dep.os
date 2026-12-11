// PROBE: pk04_quoted_dep - quoted name reaches a dependency
// ASKS: does 'import "json2/parser.os"' reach the dependency (no local file of that name exists)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 7
module Console = import "standard/1/Console.os";
module P = import "json2/parser.os";
function main() => int {
    if (P.parse() == 7) { Console.println("OK 7"); }
    return 0;
}
