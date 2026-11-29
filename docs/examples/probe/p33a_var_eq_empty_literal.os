module Console = import "standard/1/Console.os";

let s: char* = "x";
if (s == "") Console.println("p33a FAIL (should not be equal)"); else Console.println("p33a var == \"\" : PASS");
