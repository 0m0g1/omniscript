// switch on an enum. Guide says it fails with "Incompatible comparison types".
// Run it and paste the FIRST error in full: it names both types, which shows what to fix.
// Expected once working: PASS qualified, PASS second, PASS default.
module Console = import "standard/1/Console.os";

function check(name: char*, got: i64, want: i64) => void {
    if (got == want) {
        Console.print("PASS ");
        Console.println(name);
    } else {
        Console.print("FAIL ");
        Console.println(name);
        Console.print("  got:  ");
        Console.println(got);
        Console.print("  want: ");
        Console.println(want);
    }
}

enum Color { Red, Green, Blue }

let c: Color = Color.Green;
let hit: int = 0;
switch (c) {
    case Color.Red:   hit = 1; break;
    case Color.Green: hit = 2; break;
    case Color.Blue:  hit = 3; break;
}
check("qualified", hit as i64, 2);

let d: Color = Color.Blue;
hit = 0;
switch (d) {
    case Color.Blue: hit = 3; break;
    default:         hit = 9; break;
}
check("second", hit as i64, 3);

hit = 0;
switch (c) {
    case Color.Red: hit = 1; break;
    default:        hit = 9; break;
}
check("default", hit as i64, 9);
