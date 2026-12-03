// t19b_handlers.os
// Helper module for t19c. Exports one handler with the exact HS handler signature.
module HS = import "standard/1/HttpServer.os";

function handle(req: HS.Request*, res: HS.Response*) => void {
    res.text("ok");
}