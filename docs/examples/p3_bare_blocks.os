module Console = import "standard/1/Console.os";
struct Res { id: int;
    constructor(i: int) { this.id = i; }
    ~destructor() { Console.println("dtor"); }
}
// EXPECT if bare blocks have their own scope:  in / d1 / dtor / after
// EXPECT if they share the function scope:      in / after / d1 / dtor (at end)
function main() => int {
    {
        defer Console.println("d1");
        let r = Res(1);
        Console.println("in");
    }
    Console.println("after");
    return 0;
}
