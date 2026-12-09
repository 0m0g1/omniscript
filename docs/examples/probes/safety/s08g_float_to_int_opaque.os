// PROBE: S08g - double to int for out-of-range and NaN values, not foldable (S08c gave 1 = folded).
// ASKS: INT_MIN, saturation, or garbage?
module Console = import "standard/1/Console.os";

function main(argc: int, argv: char**) => int {
    let huge: double = 1.0e19 * argc;
    let zero: double = argc - 1;
    let nan: double = zero / zero;
    let neg: double = 0.0 - huge;
    let hi: int = huge as int;
    let lo: int = neg as int;
    let ni: int = nan as int;
    Console.println(`1e19 as int = ${hi}`);
    Console.println(`-1e19 as int = ${lo}`);
    Console.println(`NaN as int = ${ni}`);
    return 0;
}
