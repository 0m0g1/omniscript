class A { public n: int = 0; }
class B : A { public m: int = 0; }
function main() => int {
    let b: B* = new B();
    let a: A* = b;
    let b2: B* = a;
    return 0;
}