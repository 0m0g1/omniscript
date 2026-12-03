// t18b_global_struct_charptr_field.os
// Closes quirk #1, shape B: a global struct with char* fields.
module Console = import "standard/1/Console.os";

struct Entry { name: char*; n: int; }
let E: Entry;

function main() => int {
    E.name = "hello";
    E.n = 7;
    let ok: int = 0;
    if (E.name == "hello") { ok = ok + 1; }
    if (E.n == 7)          { ok = ok + 1; }
    if (ok == 2) { Console.println("global struct char* field ok"); }
    else         { Console.println("global struct char* field FAIL"); }
    return 0;
}