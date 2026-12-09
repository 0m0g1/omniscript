module Console = import "standard/1/Console.os";

function add(a: int, b : int) => int {
    return a + b;
}

function main() {
    let a = Console.input("what is the first number?");
    let b = Console.input("what is the second number?");
    Console.log(add(a, b))
}