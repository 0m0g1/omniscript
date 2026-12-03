// t19a_http_local_wrapper_register.os
// Known-working workaround: a LOCAL function registered as an HTTP handler.
// Pass: "get returned true" + "registered ok", exit 0.
// Fail modes:
//   get returns false        -> registration rejected (handler null or API misuse)
//   compile error on srv.get -> method-on-global quirk (separate issue, report)
module Console = import "standard/1/Console.os";
module HS = import "standard/1/HttpServer.os";

function handle(req: HS.Request*, res: HS.Response*) => void {
    res.text("ok");
}

let srv: HS.HttpServer;

function main() => int {
    let r: bool = srv.get("/x", handle);
    if (r) { Console.println("local wrapper: get returned true"); }
    else   { Console.println("local wrapper: get returned FALSE"); }
    Console.println("local wrapper handler registered ok");
    return 0;
}