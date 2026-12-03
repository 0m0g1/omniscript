// t18d_local_charptr_array.os
// Negative control: same as t18a but LOCAL. Guide says the local form works,
// so this should pass regardless of t18a. Confirms the quirk is global-vs-local.
module Console = import "standard/1/Console.os";

function main() => int {
    let NAMES: char*[4];
    NAMES[0] = "zero";
    NAMES[1] = "one";
    NAMES[2] = "two";
    NAMES[3] = "three";
    let ok: int = 0;
    if (NAMES[0] == "zero")  { ok = ok + 1; }
    if (NAMES[1] == "one")   { ok = ok + 1; }
    if (NAMES[2] == "two")   { ok = ok + 1; }
    if (NAMES[3] == "three") { ok = ok + 1; }
    if (ok == 4) { Console.println("local char*[4] ok"); }
    else         { Console.println("local char*[4] FAIL"); }
    return 0;
}