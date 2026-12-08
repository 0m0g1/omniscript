// p25_step3_ref.os - reference receivers and reference upcasts
module Console = import "standard/1/Console.os";

class A {
    public n: int = 0;
    public getN() => int { return this.n; }
    public setN(v: int) { this.n = v; }
}
class B : A { public m: int = 0; }

function check(name: char*, got: int, want: int) => void {
    if (got == want) { Console.println(`ok   ${name}`); }
    else { Console.println(`FAIL ${name}: got ${got}, want ${want}`); }
}

function setA(p: A&, v: int) => void { p.setN(v); }    // R1: reference receiver, same type, no inheritance
function setB(p: B&, v: int) => void { p.setN(v); }    // R1b: reference receiver to an inherited method
function setViaBase(p: A&, v: int) => void { p.n = v; } // R2 target: field write through base reference

function main() => int {
    let a = A();
    setA(a, 3);
    check("R1 A& receiver", a.getN(), 3);

    let b = B();
    setB(b, 4);
    check("R1b B& inherited method", b.getN(), 4);

    setA(b, 5);                                         // R2: B value to A& parameter (upcast)
    check("R2 B to A&", b.getN(), 5);

    setViaBase(b, 6);                                   // R3: field through A&
    check("R3 field via A&", b.getN(), 6);
    return 0;
}