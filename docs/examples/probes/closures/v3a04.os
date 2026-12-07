
module Console = import "standard/1/Console.os";
function main() => int {
    let a = (1 + 2) * 3;
    let v = 2;
    let m = match (v) { 1 => 10, 2 => 20, _ => 0 };
    Console.println(a + m);
    return 0;
}