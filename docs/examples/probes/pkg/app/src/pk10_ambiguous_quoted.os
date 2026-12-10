// PROBE: pk10_ambiguous_quoted - bare quoted name matching a dependency AND a local file
// ASKS: does 'import "json2.os"' (dependency json2 and local src/json2.os both match) give an error instead of silently picking one?
// EXPECT-EXIT: 1
// NOTE: EXIT 1 is the assumed code for a compile error; message should say: is ambiguous ... write "./json2.os" for the file
module Console = import "standard/1/Console.os";
module J = import "json2.os";
function main() => int { return 0; }
