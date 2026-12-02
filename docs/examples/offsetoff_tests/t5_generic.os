// EXPECT: compiles and runs; offsets come from the instantiated layout
module Console = import "standard/1/Console.os";

struct Box<T> { tag: u8; v: T; }

function offV<T>() => int { return offsetof(Box<T>, v); }

function main() => int {
    Console.println(`Box<i32>.v = ${offV<i32>()}`);  // 4
    Console.println(`Box<i64>.v = ${offV<i64>()}`);  // 8
    return 0;
}
