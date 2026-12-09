// PROBE: Xnn - one-line title
// ASKS: the question this answers
// (optional) EXPECT-EXIT: 0
module Console = import "standard/1/Console.os";

function main() => int {
    Console.println("probe running");
    return 0;
}
