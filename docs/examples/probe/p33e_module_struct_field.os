module Console = import "standard/1/Console.os";

module FP = import "standard/1/FilePicker.os";
let fp: FP.FilePicker;
if (fp.result == "") Console.println("p33e module struct field == \"\" : PASS"); else Console.println("p33e FAIL");
