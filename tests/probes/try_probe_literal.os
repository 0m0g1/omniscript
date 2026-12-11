// Guide marks `throw 42;` as unverified. If this does not compile, note the error text.
module Console = import "standard/1/Console.os";
function main() => int {
    try { throw 42; } catch (e: int) { Console.println("caught int literal"); } catch { Console.println("caught by catch-all instead"); }
    return 0;
}
