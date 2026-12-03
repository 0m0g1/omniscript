// t19c_http_module_qualified_register.os
// The quirk: pass M.handle (module-qualified) instead of a local function.
// Pass (quirk resolved):  get returns true, prints "registered ok", exit 0.
// Fail mode A (quirk confirmed at resolve): compile error like
//     "cannot resolve M.handle" / "no matching fn pointer" / "type mismatch"
//   -> that compile error IS the repro; t19a is the workaround.
// Fail mode B (quirk confirmed at runtime, silently): compiles, get returns FALSE
//   -> module-qualified name resolved to nullptr; also a real bug.
// Fail mode C (method-on-global): compile error on `srv.get` -> different quirk,
//   not this one. Report separately.
module Console = import "standard/1/Console.os";
module HS = import "standard/1/HttpServer.os";
module M  = import "docs/examples/probes/round3/t19b_handlers.os";

let srv: HS.HttpServer;

function main() => int {
    let r: bool = srv.get("/x", M.handle);
    if (r) { Console.println("module-qualified: get returned true"); }
    else   { Console.println("module-qualified: get returned FALSE"); }
    Console.println("module-qualified handler registered ok");
    return 0;
}