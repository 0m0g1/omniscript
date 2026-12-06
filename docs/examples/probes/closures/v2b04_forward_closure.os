// docs/examples/probes/closures/v2b04_forward_closure.os
// EXPECT: 15, exit 0 (a closure parameter forwarded to another closure parameter)
module Console = import "standard/1/Console.os";
function apply(cb: closure(int) => int, v: int) => int { return cb(v); }
function outer(cb: closure(int) => int, v: int) => int { return apply(cb, v); }
function main() => int {
    let k: int = 10;
    let addk = function(x: int) => int { return x + k; };
    Console.println(outer(addk, 5));
    return 0;
}
