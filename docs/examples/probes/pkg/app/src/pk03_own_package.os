// PROBE: pk03_own_package - own package module
// ASKS: does 'import probeapp.util' load src/util.os of the package the file belongs to?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 42
module Console = import "standard/1/Console.os";
module U = import probeapp.util;
function main() => int {
    if (U.answer() == 42) { Console.println("OK 42"); }
    return 0;
}
