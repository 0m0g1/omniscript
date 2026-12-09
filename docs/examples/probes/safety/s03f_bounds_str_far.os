// PROBE: S03f - Str.String index at len and far past its length.
// ASKS: s[40] gave 0 in S03e. Bounds check returning 0, or zero-filled capacity? Go far enough to leave the buffer.
module Console = import "standard/1/Console.os";
module Str = import "standard/1/String.os";

function main() => int {
    let s: Str.String;
    s.set("abc");
    Console.println(`len = ${s.len}`);
    let a: int = s[3];
    Console.println(`s[3] (at len) = ${a}`);
    Console.flush();
    let b: int = s[5000];
    Console.println(`s[5000] = ${b}`);
    Console.flush();
    let c: int = s[50000000];
    Console.println(`s[50000000] = ${c}`);
    Console.flush();
    s.free();
    return 0;
}
