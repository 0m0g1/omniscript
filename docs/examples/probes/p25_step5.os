module Console = import "standard/1/Console.os";

class A {
    private secret: int = 1;
    protected prot: int = 2;
    public pub: int = 3;
    private helper() => int { return this.secret + 10; }
    public getSecret() => int { return this.secret; }
    public setSecret(v: int) { this.secret = v; }
    public useHelper() => int { return this.helper(); }
}
class B : A {
    public getProt() => int { return this.prot; }
    public setProt(v: int) { this.prot = v; }
    public readPub() => int { return this.pub; }
}
struct S { x: int = 7; y: int = 8; }

function check(name: char*, got: int, want: int) => void {
    if (got == want) { Console.println(`ok   ${name}`); } else { Console.println(`FAIL ${name}: got ${got}, want ${want}`); } }

function main() => int {
    let a = A();
    check("A1 private field in own method", a.getSecret(), 1);
    a.setSecret(5);
    check("A2 private field write in own method", a.getSecret(), 5);
    check("A3 private method via public", a.useHelper(), 15);
    check("A4 public field from outside", a.pub, 3);
    a.pub = 4;
    check("A5 public field write from outside", a.pub, 4);
    let b = B();
    check("A6 protected read in derived", b.getProt(), 2);
    b.setProt(9);
    check("A7 protected write in derived", b.getProt(), 9);
    check("A8 public inherited field in derived", b.readPub(), 3);
    check("A9 inherited public method via B", b.getSecret(), 1);
    let p: A* = new B();
    check("A10 private via base ptr in method", p.getSecret(), 1);
    delete p;
    let s = S();
    check("A11 struct unmarked x public", s.x, 7);
    s.y = 2;
    check("A12 struct unmarked y writable", s.y, 2);
    return 0;
}
