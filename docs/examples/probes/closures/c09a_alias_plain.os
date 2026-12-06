module Console = import "standard/1/Console.os";
function main() => int {
    let f = function() => int { return 1; };
    let g = f;
    Console.println(g());
    return 0;
}
