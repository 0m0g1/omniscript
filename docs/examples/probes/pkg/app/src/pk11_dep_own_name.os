// PROBE: pk11_dep_own_name - a dependency imports its own modules by its real name
// ASKS: does acme.other's mod.os load 'acme.other.helper' (its own package) and does the app reach it as 'other'?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 11
module Console = import "standard/1/Console.os";
module O = import other;
function main() => int {
    if (O.total() == 11) { Console.println("OK 11"); }
    return 0;
}
