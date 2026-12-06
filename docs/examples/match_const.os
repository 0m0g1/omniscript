// EXPECT (const identifier patterns, then a non-const variable pattern):
// const-a
// const-b-or-c
// const-b-or-c
// none
// var-hit
// var-miss
// done
module Console = import "standard/1/Console.os";

const KA: int = 10;
const KB: int = 20;
const KC: int = 30;

function f(n: int) => void {
    match (n) {
        KA => Console.println("const-a"),
        KB, KC => Console.println("const-b-or-c"),
        _ => Console.println("none")
    }
}

function g(n: int, target: int) => void {
    match (n) {
        target => Console.println("var-hit"),
        _ => Console.println("var-miss")
    }
}

function main() => int {
    f(10);
    f(20);
    f(30);
    f(99);
    g(5, 5);
    g(5, 6);
    Console.println("done");
    return 0;
}
