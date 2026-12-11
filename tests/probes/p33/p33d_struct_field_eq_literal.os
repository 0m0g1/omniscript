module Console = import "standard/1/Console.os";
struct R { result: char* = ""; }
let r: R;

// 1. Did the default initializer run? (null here means the compare is not the problem)
if (r.result == nullptr) Console.println("p33d-1 default is NULL"); else Console.println("p33d-1 default is non-null");

// 2. Default value vs literal (the original failing test)
if (r.result == "") Console.println("p33d-2 default == \"\" : PASS"); else Console.println("p33d-2 default == \"\" : FAIL");

// 3. Same compare after an explicit assignment (isolates default-init from compare)
r.result = "";
if (r.result == "") Console.println("p33d-3 assigned \"\" == \"\" : PASS"); else Console.println("p33d-3 assigned \"\" == \"\" : FAIL");

// 4. Non-empty, both outcomes
r.result = "abc";
if (r.result == "abc") Console.println("p33d-4a == \"abc\" : PASS"); else Console.println("p33d-4a == \"abc\" : FAIL");
if (r.result != "abc") Console.println("p33d-4b != \"abc\" : FAIL"); else Console.println("p33d-4b != \"abc\" : PASS");

// 5. Copy to a local first (isolates field access from compare)
let s: char* = r.result;
if (s == "abc") Console.println("p33d-5 local copy == \"abc\" : PASS"); else Console.println("p33d-5 local copy == \"abc\" : FAIL");

// 6. Literal on the left
if ("abc" == r.result) Console.println("p33d-6 literal on left : PASS"); else Console.println("p33d-6 literal on left : FAIL");