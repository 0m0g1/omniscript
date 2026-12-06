// Expected output is in the comments. Run: os docs/examples/range_test.os
module Console = import "standard/1/Console.os";

function main() => int {
    for (i in 0...3) { Console.println(i as i64); }          // 0 1 2 3  (inclusive)
    Console.println("--");
    for (i in 0..<3) { Console.println(i as i64); }          // 0 1 2    (exclusive)
    Console.println("--");
    let n: int = 2;
    for (i in 1...n + 1) { Console.println(i as i64); }      // 1 2 3    (expression bounds)
    Console.println("--");
    for (i in 5...4) { Console.println("never"); }           // prints nothing
    for (i in 0...2) {
        for (j in 0..<2) { Console.println((i * 10 + j) as i64); }   // 0 1 10 11 20 21
    }
    Console.println("--");
    for (i in 0...5) { if (i == 1) { continue; } if (i == 3) { break; } Console.println(i as i64); }   // 0 2
    return 0;
}
