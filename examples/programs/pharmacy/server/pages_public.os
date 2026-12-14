// pharmacy/server/pages_public.os -- the public front page and customer sign-up. No login needed.
module Str = import "standard/1/String.os";
module SQ = import "standard/1/Sqlite.os";
module HS = import "standard/1/HttpServer.os";
module CStr = import "standard/1/c/string.os";
module H = import "pharmacy/server/html.os";
module A = import "pharmacy/server/auth.os";
module D = import "pharmacy/server/db.os";
module FM = import "pharmacy/server/forms.os";
module F = import "pharmacy/server/fmt.os";

function head(out: Str.String*, title: char*) => void {
    out.append("<!DOCTYPE html><html><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1\"><title>");
    H.esc(title, out);
    out.append(" - Pharmacy</title><link rel=\"stylesheet\" href=\"/static/app.css\"></head><body>");
}

// front page: header (signed out or customer), medicine search and price list
function home(req: HS.Request*, res: HS.Response*, c: A.Ctx*) => void {
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let out: Str.String;
    let q: Str.String;
    req.queryParam("q", &q);
    head(&out, "Home");
    out.append("<div class=\"top\"><span class=\"brand\">Pharmacy</span><span class=\"nav\"></span>");
    if (c.ok) {
        out.append("<form class=\"who\" method=\"post\" action=\"/logout\">");
        out.append("<a href=\"/cart\">Cart</a>");
        H.link(&out, "/account", c.username.cstr());
        H.csrf(&out, c.csrf.cstr());
        out.append("<button type=\"submit\">Log out</button></form>");
    } else {
        out.append("<span class=\"who\"><a href=\"/login\">Log in</a><a href=\"/register\">Create account</a></span>");
    }
    out.append("</div><div class=\"page\">");
    H.flashOf(&out, req);
    out.append("<h1>Check a medicine before you visit</h1><p>See our prices and what is in stock. Some medicines need a prescription, so please ask our pharmacist.</p>");
    out.append("<form class=\"bar\" method=\"get\" action=\"/\"><input type=\"text\" name=\"q\" placeholder=\"Medicine name\" value=\"");
    H.esc(q.cstr(), &out);
    out.append("\"><button type=\"submit\">Search</button></form>");
    out.append("<table><tr><th>Medicine</th><th>Form</th><th class=\"num\">Price per unit</th><th>Availability</th><th>Order</th></tr>");
    let sql: Str.String;
    sql.append("SELECT d.name, d.strength, d.form, d.price_cents, ");
    sql.append(D.ONHAND);
    sql.append(", d.id FROM drugs d WHERE d.active = 1 AND (d.name LIKE '%' || ?1 || '%' OR d.generic_name LIKE '%' || ?1 || '%') ORDER BY d.name");
    let n: int = 0;
    db.lock();
    if (db.prepare(sql.cstr(), &st)) {
        st.bindText(1, q.cstr());
        while (st.step() == SQ.ROW) {
            n = n + 1;
            out.append("<tr><td>");
            H.esc(st.colText(0), &out); out.append(" "); H.esc(st.colText(1), &out);
            out.append("</td>");
            H.td(&out, st.colText(2));
            H.tdM(&out, st.colInt(3));
            out.append("<td>");
            if (st.colInt(4) > 0) H.badge(&out, "ok", "In stock"); else H.badge(&out, "out", "Out of stock");
            out.append("</td><td>");
            if (!c.ok) out.append("<a href=\"/login\">Log in to order</a>");
            else if (st.colInt(4) > 0) {
                out.append("<form class=\"bar\" method=\"post\" action=\"/cart/add\">");
                H.csrf(&out, c.csrf.cstr());
                out.append("<input type=\"hidden\" name=\"drug\" value=\""); out.appendInt(st.colInt(5));
                out.append("\"><input type=\"text\" name=\"qty\" value=\"1\" size=\"3\"><button type=\"submit\">Add to cart</button></form>");
            }
            out.append("</td></tr>");
        }
        st.finalize();
    }
    db.unlock();
    out.append("</table>");
    if (n == 0) out.append("<p>No medicine matches that name. Try a shorter name or ask at the counter.</p>");
    H.finish(&out);
    res.html(out.cstr());
    sql.free(); q.free(); out.free();
}

function registerPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (A.loadCtx(req, &c)) { A.ctxFree(&c); res.redirect("/", 303); return; }
    A.ctxFree(&c);
    let out: Str.String;
    head(&out, "Create account");
    out.append("<div class=\"login\"><h1>Create account</h1>");
    H.flashOf(&out, req);
    out.append("<form method=\"post\" action=\"/register\"><label>Full name<input type=\"text\" name=\"full\"></label><label>Username (3 to 40 letters, numbers, . _ -)<input type=\"text\" name=\"username\"></label>");
    out.append("<label>Password (at least 8 characters)<input type=\"password\" name=\"password\"></label><label>Password again<input type=\"password\" name=\"password2\"></label>");
    out.append("<button type=\"submit\">Create account</button></form><p>Have an account? <a href=\"/login\">Log in</a></p><p><a href=\"/\">Back to home</a></p></div></body></html>");
    res.html(out.cstr());
    out.free();
}

function validName(s: char*) => bool {
    let n: u64 = CStr.strlen(s);
    if (n < 3 || n > 40) return false;
    let i: u64 = 0;
    while (i < n) {
        let ch: int = s[i] as int;
        if (!((ch >= 97 && ch <= 122) || (ch >= 65 && ch <= 90) || (ch >= 48 && ch <= 57) || ch == 46 || ch == 95 || ch == 45)) return false;
        i = i + 1;
    }
    return true;
}

function taken(name: char*) => bool {
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let found: bool = false;
    if (db.prepare("SELECT 1 FROM users WHERE lower(username) = lower(?)", &st)) {
        st.bindText(1, name);
        found = st.step() == SQ.ROW;
        st.finalize();
    }
    return found;
}

function registerPost(req: HS.Request*, res: HS.Response*) => void {
    let f: FM.Form;
    FM.parse(req.body.cstr(), &f);
    let db: SQ.Db* = D.handle();
    let err: char* = nullptr;
    if (!H.has(f.get("full")) || CStr.strlen(f.get("full")) > 80) err = "Enter your full name (80 characters at most).";
    else if (!validName(f.get("username"))) err = "Username must be 3 to 40 letters, numbers, dots, dashes or underscores.";
    else if (CStr.strlen(f.get("password")) < 8 || CStr.strlen(f.get("password")) > 200) err = "Password must be 8 to 200 characters.";
    else if (CStr.strcmp(f.get("password"), f.get("password2")) != 0) err = "The two passwords do not match.";
    if (err == nullptr) {
        db.lock();
        // the role is fixed here: nothing in the request can choose it
        if (taken(f.get("username"))) err = "That username is taken. Choose another.";
        else if (!A.addUser(f.get("username"), f.get("full"), f.get("password"), "customer")) err = "Could not create the account. Try again.";
        db.unlock();
    }
    if (err != nullptr) H.redirectMsg(res, "/register", "err", err);
    else H.redirectMsg(res, "/login", "ok", "Account created. Log in to continue.");
    f.free();
}
