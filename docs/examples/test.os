module Console = import "standard/1/Console.os";
struct R { result: char* = ""; }

let g: R;                       // global

function main() => int {
    let l: R;                   // local
    if (g.result == nullptr) Console.println("g NULL"); else Console.println("g ok");
    if (l.result == nullptr) Console.println("l NULL"); else Console.println("l ok");
    return 0;
}