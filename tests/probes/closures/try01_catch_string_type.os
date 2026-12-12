// tests/probes/closures/try01_catch_string_type.os
// EXPECT: boom, then boom2, then boom3, exit 0
// `catch (e: string)` takes a thrown string literal, a thrown char*, and a thrown `string` variable.
module Console = import "standard/1/Console.os";
function main() => int {
    try { throw "boom"; } catch (e: string) { Console.println(e); }          // literal
    let p: char* = "boom2";
    try { throw p; } catch (e: string) { Console.println(e); }               // char* variable
    let s: string = "boom3";
    try { throw s; } catch (e: char*) { Console.println(e); }                // string variable, caught as char*
    return 0;
}
