module Console = import "standard/1/Console.os";

class A {
    public n: int = 1;
    public get() => int { return this.n; }
}

// error: get is not static
Console.println(`${A.get()}`);
