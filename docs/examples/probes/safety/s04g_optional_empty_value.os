// PROBE: S04g - `.value` on an EMPTY optional passed as a parameter.
// ASKS: trap, throw, zero, or garbage?
module Console = import "standard/1/Console.os";

function g(o: int?) => int {
    return o.value;
}

function main() => int {
    Console.println("before"); Console.flush();
    let v: int = g(null);
    Console.println(`g(null) = ${v}`);
    return 0;
}
