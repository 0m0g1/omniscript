// Calculator.os - a simple calculator.
// Run:  os Calculator.os
// (If standard/1/ is not found, run from the project root: paths resolve from the launch folder.)

module Console = import "standard/1/Console.os";

function main() => int {
    Console.println("=== Simple calculator ===");

    let again: bool = true;
    while (again) {
        // readInt keeps asking until the user types a whole number, so there is no parsing code here.
        let a: i64 = Console.readInt("First number:  ");
        let op: char = Console.readChar("Operator (+ - * / %): ");
        let b: i64 = Console.readInt("Second number: ");

        let result: i64 = 0;
        let ok: bool = true;

        if (op == '+') {
            result = a + b;
        } else if (op == '-') {
            result = a - b;
        } else if (op == '*') {
            result = a * b;
        } else if (op == '/') {
            // Integer division by zero crashes the program, so check first.
            if (b == 0) ok = false; else result = a / b;
        } else if (op == '%') {
            if (b == 0) ok = false; else result = a % b;
        } else {
            Console.println("Unknown operator. Use + - * / %");
            ok = false;
        }

        if (ok) {
            Console.print(a);
            Console.print(" ");
            Console.print(op);
            Console.print(" ");
            Console.print(b);
            Console.print(" = ");
            Console.println(result);
        } else if (op == '/' || op == '%') {
            Console.println("Cannot divide by zero.");
        }

        Console.println();
        again = Console.readYesNo("Another calculation? (y/n) ");
    }

    Console.println("Goodbye!");
    return 0;
}
