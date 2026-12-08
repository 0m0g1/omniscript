class S {
    public abstract area() => int;
}
class Sq : S {
    public override area() => int { return 7; }
}
let s = new Sq();
module Console = import "standard/1/Console.os";
Console.println(`${s.area()}`);