module Console = import "standard/1/Console.os";

class Base {
    public virtual ~destructor() { Console.println(`~Base`); }
}
class Derived : Base {
    public ~destructor() { Console.println(`~Derived`); }
}
class Plain {
    public ~destructor() { Console.println(`~Plain`); }
}
class PlainD : Plain {
    public ~destructor() { Console.println(`~PlainD`); }
}

function kill(p: Base*) { delete p; }
function kill2(p: Plain*) { delete p; }
function scoped() { let d = Derived(); }

kill(new Derived());
kill2(new PlainD());
scoped();
// EXPECT:
// ~Derived
// ~Base
// ~Plain
// ~Derived
// ~Base
