// PROBE: pk14_up_with_dotdot - ../ may leave the package
// ASKS: does an explicit '../../outside.os' (a file above the package folder) load?
// EXPECT-EXIT: 0
// EXPECT-OUT: OK 3
module Console = import "standard/1/Console.os";
module O = import "../../outside.os";
function main() => int {
    if (O.o() == 3) { Console.println("OK 3"); }
    return 0;
}
