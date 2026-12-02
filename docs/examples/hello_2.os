module Console = import "standard/1/Console.os";

function main() => int {
    Console.println("hello from omniscript");
    Console.print("no newline, ");
    Console.println("then newline");
    Console.println(42);
    Console.println(3.5);
    Console.info("info line");
    Console.warn("warn line");
    Console.error("error line");
    Console.flush();
    return 0;
}
