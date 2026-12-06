// Guide marks `catch (e: string)` as unverified. If this does not compile, note the error text.
module Console = import "standard/1/Console.os";
function main() => int {
    try { throw "boom"; } catch (e: string) { Console.println("caught as string"); } catch { Console.println("caught by catch-all instead"); }
    return 0;
}
