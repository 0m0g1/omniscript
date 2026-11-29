module Console = import "standard/1/Console.os";
module FP = import "standard/1/FilePicker.os";
let fp: FP.FilePicker;

if (fp.result == nullptr) Console.println("p33e-1 default is NULL"); else Console.println("p33e-1 default is non-null");
if (fp.result == "") Console.println("p33e-2 default == \"\" : PASS"); else Console.println("p33e-2 default == \"\" : FAIL");

fp.result = "";
if (fp.result == "") Console.println("p33e-3 assigned \"\" == \"\" : PASS"); else Console.println("p33e-3 assigned \"\" == \"\" : FAIL");

fp.result = "abc";
if (fp.result == "abc") Console.println("p33e-4 == \"abc\" : PASS"); else Console.println("p33e-4 == \"abc\" : FAIL");