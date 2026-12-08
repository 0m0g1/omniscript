module Console = import "standard/1/Console.os";

abstract class Shape {
    public abstract area() => int;
    public describe() => int { return this.area() + 1; }
    public virtual ~destructor() { Console.println(`~Shape`); }
}

class Sq : Shape {
    side: int = 4;
    public override area() => int { return this.side * this.side; }
    public ~destructor() { Console.println(`~Sq`); }
}

let g = Sq();
Console.println(`${g.describe()}`);
// EXPECT:
// 17
// ~Sq
// ~Shape
