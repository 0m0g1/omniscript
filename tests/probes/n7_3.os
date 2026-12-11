module Console = import "standard/1/Console.os";

class A {
    private static hidden: int = 3;
}

// error: hidden is private
Console.println(`${A.hidden}`);
