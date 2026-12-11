module Console = import "standard/1/Console.os";

abstract class Shape {
    public abstract area() => int;
    public virtual name() => int { return 0; }
    public describe() => int { return this.area() * 10 + this.name(); }
}

class Sq : Shape {
    side: int = 0;
    public constructor(s: int) { this.side = s; }
    public override area() => int { return this.side * this.side; }
    public override name() => int { return 1; }
}

class Rect : Shape {
    w: int = 0;
    h: int = 0;
    public constructor(a: int, b: int) { this.w = a; this.h = b; }
    public override area() => int { return this.w * this.h; }
    public override name() => int { return 2; }
}

function area_of(s: Shape*) => int { return s.area(); }
function name_of(s: Shape*) => int { return s.name(); }
function describe_of(s: Shape*) => int { return s.describe(); }

let a = new Sq(3);
let b = new Rect(2, 5);
Console.println(`${area_of(a)} ${area_of(b)}`);
Console.println(`${name_of(a)} ${name_of(b)}`);
Console.println(`${describe_of(a)} ${describe_of(b)}`);
delete a;
delete b;
// EXPECT:
// 9 10
// 1 2
// 91 102
