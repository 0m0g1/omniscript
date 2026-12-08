module Console = import "standard/1/Console.os";
class A { private secret: int = 1; protected prot: int = 2; public pub: int = 3;
    private helper() => int { return 1; }
    public ok() => int { return 0; } }
class B : A { public m() => int { return 0; } }
// EXPECT: compile error: 'z' is private in class 'U' (class default is private)
class U { z: int = 1; }
let u = U(); let x = u.z;
