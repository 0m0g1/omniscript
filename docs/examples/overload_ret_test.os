// docs/examples/overload_ret_test.os
// Expect one error on the second f: overloads cannot differ only by return type.
function f(x: int) => int { return x; }
function f(x: int) => i64 { return 5; }
function g(x: int) => int { return x; }
function g(x: i64) => int { return 1; }   // fine: different parameters
function main() => int { return g(1); }
