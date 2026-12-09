// PROBE: S04h - S04b showed a null WRITE ends as "uncaught exception", exit 1. Is it a real language throw?
// ASKS: can try/catch catch it? What type is thrown?
module Console = import "standard/1/Console.os";

struct Pt { x: int = 5; y: int = 6; }

function main() => int {
    let p: Pt* = nullptr;
    try {
        p.x = 42;
        Console.println("write returned normally");
    } catch (e: char*) {
        Console.println(`caught char*: ${e}`);
    } catch (e: int) {
        Console.println(`caught int: ${e}`);
    } catch {
        Console.println("caught something (catch-all)");
    }
    Console.println("after try");
    return 0;
}
