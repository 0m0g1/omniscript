module Console = import "standard/1/Console.os";
function apply(cb: fn() => int) => int { return cb(); }
function main() => int {
    let k: int = 1;
    let f = function() => int { return k; };
    Console.println(apply(f));
    return 0;
}
