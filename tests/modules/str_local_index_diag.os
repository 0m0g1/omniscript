// tests/probes/str_local_index_diag.os
// Diagnostic for the head[i] bug. Send back the whole output.
// Correct values: 35 ('#') on every line except F2 and G, which are 118 ('v').
module Io = import "standard/1/c/console.os";

function viaParam(p: char*) => void {
    Io.printf("A param            : %d\n", p[0] as int);
}

function main() => int {
    let a: char* = "#version 330 core";
    Io.printf("B local, as int    : %d\n", a[0] as int);
    let c: char = a[0];
    Io.printf("C local, via char  : %d\n", c as int);
    let b: char* = a;
    Io.printf("D copy of local    : %d\n", b[0] as int);
    let k: int = 0;
    Io.printf("E index var        : %d\n", a[k] as int);
    let f: char* = "#version 330 core";
    let kk: int = 1;
    Io.printf("F second local    : %d  (expect 35)\n", f[0] as int);
    Io.printf("F2 index var [1]  : %d  (expect 118)\n", f[kk] as int);
    viaParam(a);
    Io.printf("G second char      : %d\n", a[1] as int);
    return 0;
}
