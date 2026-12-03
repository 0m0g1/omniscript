// t18c_global_struct_charptr_array.os
// Closes quirk #1, shape C: a global array of structs, each with a char* field.
module Console = import "standard/1/Console.os";

struct Entry { name: char*; n: int; }
let E: Entry[3];

function main() => int {
    E[0].name = "a"; E[0].n = 1;
    E[1].name = "b"; E[1].n = 2;
    E[2].name = "c"; E[2].n = 3;
    let ok: int = 0;
    if (E[0].name == "a") { ok = ok + 1; }
    if (E[1].name == "b") { ok = ok + 1; }
    if (E[2].name == "c") { ok = ok + 1; }
    if (E[0].n == 1)      { ok = ok + 1; }
    if (ok == 4) { Console.println("global Entry[3] char* ok"); }
    else         { Console.println("global Entry[3] char* FAIL"); }
    return 0;
}