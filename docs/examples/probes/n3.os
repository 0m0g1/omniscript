class A { public n: int = 0; }
class B : A { public m: int = 0; }
function main() => int {
    let b = B();
    let a: A = b;
    return 0;
}