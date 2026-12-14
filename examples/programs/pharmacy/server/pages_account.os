// pharmacy/server/pages_account.os -- the signed-in user's own account: details and change password.
module Str = import "standard/1/String.os";
module SQ = import "standard/1/Sqlite.os";
module HS = import "standard/1/HttpServer.os";
module CR = import "standard/1/Crypto.os";
module CStr = import "standard/1/c/string.os";
module H = import "pharmacy/server/html.os";
module A = import "pharmacy/server/auth.os";
module D = import "pharmacy/server/db.os";
module FM = import "pharmacy/server/forms.os";

function accountPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (!A.need(req, res, &c, 1)) return;
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let out: Str.String;
    H.start(&out, req, "Account", c.rank, c.username.cstr(), c.csrf.cstr());
    out.append("<table><tr><th>Username</th><th>Name</th><th>Role</th><th>Member since</th></tr><tr>");
    db.lock();
    if (db.prepare("SELECT username, full_name, role, created_at FROM users WHERE id = ?", &st)) {
        st.bindInt(1, c.userId);
        if (st.step() == SQ.ROW) { H.td(&out, st.colText(0)); H.td(&out, st.colText(1)); H.td(&out, st.colText(2)); H.td(&out, st.colText(3)); }
        st.finalize();
    }
    db.unlock();
    out.append("</tr></table><h2>Change password</h2><form class=\"form\" method=\"post\" action=\"/account/password\">");
    H.csrf(&out, c.csrf.cstr());
    out.append("<label>Current password<input type=\"password\" name=\"current\"></label>");
    out.append("<label>New password (at least 8 characters)<input type=\"password\" name=\"new1\"></label>");
    out.append("<label>New password again<input type=\"password\" name=\"new2\"></label>");
    out.append("<button type=\"submit\">Change password</button></form>");
    H.finish(&out);
    res.html(out.cstr());
    out.free();
    A.ctxFree(&c);
}

function passwordPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!A.needPost(req, res, &c, &f, 1)) return;
    let db: SQ.Db* = D.handle();
    let err: char* = nullptr;
    if (CStr.strlen(f.get("new1")) < 8) err = "The new password must be at least 8 characters.";
    else if (CStr.strlen(f.get("new1")) > 200) err = "The new password is too long.";
    else if (CStr.strcmp(f.get("new1"), f.get("new2")) != 0) err = "The two new passwords do not match.";
    if (err == nullptr) {
        let st: SQ.Stmt;
        let good: bool = false;
        db.lock();
        if (db.prepare("SELECT pass_hash FROM users WHERE id = ?", &st)) {
            st.bindInt(1, c.userId);
            if (st.step() == SQ.ROW) good = CR.verifyPassword(f.get("current"), st.colText(0));
            st.finalize();
        }
        db.unlock();
        if (!good) err = "The current password is not correct.";
    }
    if (err == nullptr) {
        let h: Str.String;
        let ok: bool = A.hashPw(f.get("new1"), &h);
        if (ok) {
            let st2: SQ.Stmt;
            ok = false;
            db.lock();
            if (db.prepare("UPDATE users SET pass_hash = ? WHERE id = ?", &st2)) {
                st2.bindText(1, h.cstr()); st2.bindInt(2, c.userId);
                ok = st2.step() == SQ.DONE;
                st2.finalize();
            }
            db.unlock();
        }
        h.free();
        if (!ok) err = "Could not change the password.";
    }
    if (err != nullptr) H.redirectMsg(res, "/account", "err", err);
    else H.redirectMsg(res, "/account", "ok", "Password changed.");
    A.release(&c, &f);
}
