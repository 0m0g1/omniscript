module Console = import "standard/1/Console.os";
abstract class S {
    public abstract area() => int;
    public virtual tag() => int { return 1; }
    public virtual final lock() => int { return 5; }
}
class Sq : S {
    public override area() => int { return 7; }
}
abstract class Mid : S {
    public override tag() => int { return 2; }
}
class Leaf : Mid {
    public override area() => int { return 9; }
}
let s = new Sq();
let l = new Leaf();
Console.println(`${s.area()} ${s.tag()} ${l.area()} ${l.tag()} ${l.lock()}`);
// EXPECT: prints 7 1 9 2 5 (static calls: virtual dispatch is 6d)
