// PROBE: pk15_walk_stops_at_root - the search for bare quoted files stops at the package root
// ASKS: is 'import "outside.os"' (file one folder above the package, no ../) NOT found?
// EXPECT-EXIT: 1
module Console = import "standard/1/Console.os";
module O = import "outside.os";
function main() => int { return 0; }
