module Console = import "standard/1/Console.os";

class A {
    private static secret() => int { return 7; }
}

// error: secret is private
Console.println(`${A.secret()}`);
