module Console = import "standard/1/Console.os";
function mk() => int { return 1; }
let g: closure(int) => int = mk;
function main() => int { return 0; }
