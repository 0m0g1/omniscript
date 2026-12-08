module Console = import "standard/1/Console.os";

class Counter {
    public n: int = 5;
    public static twice(x: int) => int { return x * 2; }
    public static add(a: int, b: int) => int { return a + b; }
    private static secret() => int { return 7; }
    public static viaSecret() => int { return Counter.secret() + 1; }
    public get() => int { return this.n; }
}

class Sub : Counter { }

Console.println(`${Counter.twice(21)}`);
Console.println(`${Counter.add(3, 4)}`);
Console.println(`${Counter.viaSecret()}`);
Console.println(`${Sub.twice(5)}`);
let c = Counter();
Console.println(`${c.get()}`);
