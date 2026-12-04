// PROBE: P06_packed_generic_static_assert
// WHAT: static_assert(sizeof(Box<u32>) == 5): compile-time view
// EXPECT: NONE
// MODE: run
module Console = import "standard/1/Console.os";

function R(tag: char*, v: i64) => void {
    Console.print("RESULT ");
    Console.print(tag);
    Console.print(" ");
    Console.println(v);
}

packed struct Box06<T> { a: u8; b: T; }
function chk06() => void { static_assert(sizeof(Box06<u32>) == 5, "packed generic must be 5"); }

function main() => int {
    chk06();
    R("P06", 1);
    return 0;
}
