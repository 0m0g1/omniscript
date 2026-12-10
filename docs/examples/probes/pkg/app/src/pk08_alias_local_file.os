// PROBE: pk08_alias_local_file - quoted name without alias target resolves to a local file
// ASKS: does 'import "helpers" as H;' find src/helpers.os (no dependency named helpers)?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 5
module Console = import "standard/1/Console.os";
import "helpers" as H;
function main() => int {
    if (H.help() == 5) { Console.println("OK 5"); }
    return 0;
}
