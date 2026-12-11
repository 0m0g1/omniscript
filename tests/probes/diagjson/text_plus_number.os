// --dry --diag-json must report the text + number error with a quick fix. Run test.ps1.
module Console = import "standard/1/Console.os";

function main() => int {
    let ans: int = 5;
    Console.log("wrong the answer was" +  ans)
    return 0;
}
