// t16_dup_enum_member.os
// Closes: two plain enums with a duplicate member name.
// Pass: bare X == A.X (first registration wins); B.X still reachable via `B.`
// Fail patterns:
//   compile error  -> Patch 1 errors instead of skipping
//   bare X == 200  -> second registration won (order reversed)
//   B.X fails      -> qualified path broken when name collides
module Console = import "standard/1/Console.os";

enum A { X = 100, Y = 101 }
enum B { X = 200, Z = 201 }

function main() => int {
    let x_bare: int = X;                // expect 100
    if (x_bare == 100) { Console.println("bare X = A.X ok"); }
    else if (x_bare == 200) { Console.println("bare X = B.X (second won)"); }
    else { Console.println("bare X = unexpected"); }

    let bx: int = B.X;
    if (bx == 200) { Console.println("B.X qualified ok"); } else { Console.println("B.X FAIL"); }

    let bz: int = B.Z;
    if (bz == 201) { Console.println("B.Z ok"); } else { Console.println("B.Z FAIL"); }

    let ay: int = A.Y;
    if (ay == 101) { Console.println("A.Y ok"); } else { Console.println("A.Y FAIL"); }

    let a: A = A.X;
    let b: B = B.X;
    Console.println("both enum types usable");
    return 0;
}