module Console = import "standard/1/Console.os";
// Does a backtick string work where char* is expected? Record the result or the error.
function main() => int {
    let n: int = 7;
    let s = `n = ${n}`;
    Console.println(s);
    let t: char* = `n = ${n}`;
    Console.println(t);
    return 0;
}
