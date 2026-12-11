// PROBE: pk12_strict_visibility - a dependency cannot see the app's dependencies
// ASKS: does importing 'bad' fail because bad's own code imports json2, which bad did not declare?
// EXPECT-EXIT: 1
// NOTE: message should say: Module 'json2' not found
module Console = import "standard/1/Console.os";
module B = import bad;
function main() => int { return 0; }
