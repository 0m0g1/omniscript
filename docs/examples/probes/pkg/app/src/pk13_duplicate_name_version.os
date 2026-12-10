// PROBE: pk13_duplicate_name_version - two folders claim the same name@version
// ASKS: do json2 (libs/json2-a) and dupe (libs/dupe), both acme.json@2.1.0, give an error when both are imported?
// EXPECT-EXIT: 1
// NOTE: message should say: Two different packages are both 'acme.json@2.1.0'
module Console = import "standard/1/Console.os";
module A = import json2;
module B = import dupe;
function main() => int { return 0; }
