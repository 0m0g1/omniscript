// PROBE: n05 - `interface` stays an ordinary name elsewhere
// ASKS: does `let interface = 5;` still work (soft keyword)?
module Console = import "standard/1/Console.os";

function main() => int {
    let interface = 5;
    if (interface == 5) { Console.println("OK"); return 0; }
    return 1;
}
