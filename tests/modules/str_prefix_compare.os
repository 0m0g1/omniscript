// tests/probes/str_prefix_compare.os
// EXPECT: stopped at 17 (17 = correct): src 10, head 10
// Bug: prints "stopped at 0 ... src 35, head 1919252003". head[i] on a local `char*` initialised from a
// literal reads 4 bytes (0x72657623 = "#ver") while src[i] on a parameter reads 1.
module Io = import "standard/1/c/console.os";

function check(src: char*) => void {
    let head: char* = "#version 330 core";
    let i: int = 0;
    while (i < 17 && (src[i] as int) == (head[i] as int)) { i = i + 1; }
    Io.printf("stopped at %d (17 = correct): src %d, head %d\n", i, src[i] as int, head[i] as int);
}

function main() => int {
    check("#version 330 core\nvoid main() {}\n");
    return 0;
}
