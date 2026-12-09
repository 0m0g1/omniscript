// PROBE: e03 - generic type with a hook
// ASKS: does `Box<T> can as T` work, with T spelled as declared?
module Console = import "standard/1/Console.os";

struct Box<T> { v: T; }
Box<T> can as T { return this.v; }

function main() => int {
    let b: Box<i64>;
    b.v = 42;
    let n = b as i64;
    if (n == 42) { Console.println("OK"); return 0; }
    Console.println("wrong value");
    return 1;
}
