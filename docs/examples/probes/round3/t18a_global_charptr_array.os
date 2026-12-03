// t18a_global_charptr_array.os
// Closes quirk #1, shape A: a global `char*[4]` array.
// Pass: all four slots read back what was written.
module Console = import "standard/1/Console.os";

let NAMES: char*[4];

function main() => int {
    NAMES[0] = "zero";
    NAMES[1] = "one";
    NAMES[2] = "two";
    NAMES[3] = "three";
    let ok: int = 0;
    if (NAMES[0] == "zero")  { ok = ok + 1; }
    if (NAMES[1] == "one")   { ok = ok + 1; }
    if (NAMES[2] == "two")   { ok = ok + 1; }
    if (NAMES[3] == "three") { ok = ok + 1; }
    if (ok == 4) { Console.println("global char*[4] ok"); }
    else         { Console.println("global char*[4] FAIL"); }
    return 0;
}