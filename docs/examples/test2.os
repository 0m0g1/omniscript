module Console = import "standard/1/Console.os";
class Shape {
    public virtual area() => int { return 0; }
    public plus(k: int) => int { return area() + k; }
    public show() {
        let a = area();
        let b: int = 0;

        Console.println(`${area()} ${this.area()} ${a} ${b} ${plus(1)}`);
    }
}
class Sq : Shape {
    public override area() => int { return 4; }
    public inherited() { show(); }
}
let s = Sq();
s.show();
s.inherited();
