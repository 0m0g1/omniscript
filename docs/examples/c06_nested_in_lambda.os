// docs/examples/probes/closures/c06_nested_in_lambda.os
// EXPECT: 111, exit 0
module Console = import "standard/1/Console.os";
function main() => int {
    let top: int = 100;
    let mid = function() => int {
        let m: int = 10;
        let inner = function() => int { return top + m + 1; };
        return inner();
    };
    Console.println(mid());
    return 0;
}
