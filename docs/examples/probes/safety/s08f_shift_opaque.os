// PROBE: S08f - shift counts at and past the bit width, not foldable (S08c gave 1 for all = folded UB).
// ASKS: does hardware masking apply (1 << 33 == 2) or is it something else?
module Console = import "standard/1/Console.os";

function main(argc: int, argv: char**) => int {
    let one: int = argc;
    let s31: int = 30 + argc;
    let s32: int = 31 + argc;
    let s33: int = 32 + argc;
    let neg: int = 0 - argc;
    let r31: int = one << s31;
    let r32: int = one << s32;
    let r33: int = one << s33;
    let rneg: int = one << neg;
    Console.println(`1 << 31 = ${r31}`);
    Console.println(`1 << 32 = ${r32}`);
    Console.println(`1 << 33 = ${r33}`);
    Console.println(`1 << -1 = ${rneg}`);
    return 0;
}
