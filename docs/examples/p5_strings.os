module Console = import "standard/1/Console.os";
// EXPECT (isString(8) regression): 1 / 1 / 0 / 1
function main() => int {
    let s: char* = "ab";
    Console.println(s == "ab");
    let t = "a" + "b";
    Console.println(t == "ab");
    Console.println(s == "ac");
    Console.println("x" == "x");
    return 0;
}
