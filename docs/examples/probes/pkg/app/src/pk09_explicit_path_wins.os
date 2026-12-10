// PROBE: pk09_explicit_path_wins - ./ is a file, never a dependency
// ASKS: does 'import "./json2.os"' load the local file src/json2.os and not the dependency json2?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK local
module Console = import "standard/1/Console.os";
module F = import "./json2.os";
function main() => int {
    if (F.which() == 1) { Console.println("OK local"); }
    return 0;
}
