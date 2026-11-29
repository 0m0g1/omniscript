module Console = import "standard/1/Console.os";
struct R { result: char* = ""; }
let r: R;
if (r.result == "") Console.println("p33d struct field == \"\" : PASS"); else Console.println("p33d FAIL");
r.result = "abc";
if (r.result != "") Console.println("p33d struct field != \"\" : PASS");
