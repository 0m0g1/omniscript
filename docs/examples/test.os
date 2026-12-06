module Console = import "standard/1/Console.os";

function run(cb: closure(int) => int, g: fn(int) => int) => int {
    let k = 5;
    let f = function(x: int) => int { return x + k; };
    let h = function(y: int) => int { return y * 2; };
    try {
        throw "boom";
    } catch (e: char*) {
        Console.println(e);
    } catch { }
    match (k) {
        1 => Console.println("one"),
        4...9 => { Console.println("4-9"); }
        _ => Console.println("other")
    }
    return f(1) + h(2) + cb(3);
}