module Console = import "standard/1/Console.os";

try { throw "boom"; } catch (e: char*) { Console.println(e); }
Console.println("after");
