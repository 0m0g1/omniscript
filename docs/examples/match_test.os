module Console = import "standard/1/Console.os";
// EXPECT, one per line, in this order:
// one, two-or-three, two-or-three, range 4-9, range 4-9, other,
// mid, high, high,
// 0, 1, 3            (2 continues, 4 breaks: both act on the for loop)
// 42 matched, done
function classify(n: int) => void {
    match (n) {
        1 => Console.println("one"),
        2, 3 => Console.println("two-or-three")
        4...9 => { Console.println("range 4-9") }
        _ => Console.println("other")
    }
}
function main() => int {
    classify(1);
    classify(2);
    classify(3);
    classify(4);
    classify(9);
    classify(10);
    let n: int = 5;
    match (n) { 0..<3 => Console.println("low"), 3..<7 => Console.println("mid"), _ => Console.println("high") }
    n = 7;
    match (n) { 0..<3 => Console.println("low"), 3..<7 => Console.println("mid"), _ => Console.println("high") }
    n = 99;
    match (n) { 0..<3 => Console.println("low"), 3..<7 => Console.println("mid"), _ => Console.println("high") }
    for (let i: int = 0; i < 10; i = i + 1) {
        match (i) {
            2 => continue
            4 => break
            _ => Console.println(i)
        }
        // note: 2 prints nothing, loop ends at 4
    }
    match (42) { 42 => Console.println("42 matched"), _ => Console.println("no") }
    Console.println("done");
    return 0;
}
