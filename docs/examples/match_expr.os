// EXPECT:
// one
// two-or-three
// mid
// other
// 20
// 11
// zero
// small
// big
// b
// 70
// 100
// 1
// 2
// done
module Console = import "standard/1/Console.os";

struct P { k: int = 7; }

function word(n: int) => char* {
    return match (n) {
        1 => "one",
        2, 3 => "two-or-three",
        4...9 => "mid",
        _ => "other"
    };
}

function size(n: int) => char* {
    return match (n) {
        0 => "zero",
        _ => match (n) { 1...9 => "small", _ => "big" }
    };
}

function main() => int {
    Console.println(word(1));
    Console.println(word(3));
    Console.println(word(5));
    Console.println(word(50));

    let k: int = 2;
    let a: int = match (k) { 1 => 10, 2 => 20, _ => 0 };
    Console.println(a);
    let s: int = 1 + match (k) { 2 => 10, _ => 0 };
    Console.println(s);

    Console.println(size(0));
    Console.println(size(5));
    Console.println(size(50));

    Console.println(match (k) { 1 => "a", _ => "b" });

    let p: P;
    let pv: int = match (p.k) { 7 => 70, _ => 0 };
    Console.println(pv);

    for (let i: int = 0; i < 3; i = i + 1) {
        let r: int = match (i) { 0 => 100, _ => i };
        Console.println(r);
    }
    Console.println("done");
    return 0;
}
