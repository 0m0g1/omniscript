// PROBE: S04e - does `int?` work as a local at all? (S04c: `let o: int? = null;` typed o as Int32.)
// ASKS: with a value, is `.value` accepted? Record the exact compile error if not.
module Console = import "standard/1/Console.os";

function main() => int {
    let o: int? = 5;
    let v: int = o.value;
    Console.println(`o.value = ${v}`);
    return 0;
}
