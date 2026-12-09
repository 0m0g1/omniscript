// PROBE: S08d - integer divide / modulo by zero with a value the compiler cannot fold (S08b gave 1 = folded UB).
// ASKS: access-violation style crash, exception, or silent value?
module Console = import "standard/1/Console.os";

function main(argc: int, argv: char**) => int {
    let z: int = argc - 1;
    let ten: int = 10;
    Console.println("before divide"); Console.flush();
    let d: int = ten / z;
    Console.println(`10 / z = ${d}`); Console.flush();
    let m: int = ten % z;
    Console.println(`10 % z = ${m}`);
    return 0;
}
