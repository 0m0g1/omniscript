// PROBE: S04f - `int?` as a parameter: valueOr and == null.
// ASKS: do optionals work through parameters when they fail as locals?
module Console = import "standard/1/Console.os";

function f(o: int?) => int {
    if (o == null) { return 0 - 1; }
    return o.valueOr(7);
}

function main() => int {
    Console.println(`f(null) = ${f(null)}`);
    Console.println(`f(3) = ${f(3)}`);
    return 0;
}
