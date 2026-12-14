// PROBE: p_iface_inherit - interface B : A inherits methods, and can B also promises A
// EXPECT-EXIT: 0
// EXPECT-OUT: 67
// EXPECT-OUT: 7
module Console = import "standard/1/Console.os";
interface Named { id() => int; }
interface Shape : Named { area() => int; scaled(k: int) => int; }
interface Solid : Shape { vol() => int; }
struct Cube { n: int = 3; id() => int { return 7; } area() => int { return this.n; } scaled(k: int) => int { return this.n * k; } vol() => int { return 27; } }
Cube can Solid
function useN(x: Named*) => int { return x.id(); }
function main() => int {
  let c = Cube(); let s: Solid* = &c;
  Console.println(s.id() + s.area() + s.scaled(10) + s.vol());
  Console.println(useN(&c));
  return 0; }
