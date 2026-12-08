module Console = import "standard/1/Console.os";

class Counter {
    public static count: int = 10;
    private static hidden: int = 3;
    public n: int = 1;
    public static bump() => int { Counter.count = Counter.count + 1; return Counter.count; }
    public static peek() => int { return Counter.hidden; }
}

class Sub : Counter { }

Console.println(`${Counter.count}`);
Console.println(`${Counter.bump()}`);
Counter.count = 20;
Console.println(`${Counter.count}`);
Console.println(`${Sub.count}`);
Console.println(`${Counter.peek()}`);
let c = Counter();
Console.println(`${c.n}`);
