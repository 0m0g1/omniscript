// pharmacy/server/pages_suppliers.os -- suppliers: list, add, edit (pharmacist and admin).
module Str = import "standard/1/String.os";
module SQ = import "standard/1/Sqlite.os";
module HS = import "standard/1/HttpServer.os";
module CStr = import "standard/1/c/string.os";
module H = import "pharmacy/server/html.os";
module A = import "pharmacy/server/auth.os";
module D = import "pharmacy/server/db.os";
module FM = import "pharmacy/server/forms.os";

// shared form for add / edit. id = 0 for a new supplier; name/phone/email prefill it.
function supplierFields(out: Str.String*, c: A.Ctx*, action: char*, name: char*, phone: char*, email: char*, button: char*) => void {
    out.append("<form class=\"form\" method=\"post\" action=\"");
    H.esc(action, out);
    out.append("\">");
    H.csrf(out, c.csrf.cstr());
    out.append("<label>Name<input type=\"text\" name=\"name\" value=\"");
    H.esc(name, out);
    out.append("\"></label><label>Phone<input type=\"text\" name=\"phone\" value=\"");
    H.esc(phone, out);
    out.append("\"></label><label>Email<input type=\"text\" name=\"email\" value=\"");
    H.esc(email, out);
    out.append("\"></label><button type=\"submit\">");
    H.esc(button, out);
    out.append("</button></form>");
}

function suppliersPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (!A.need(req, res, &c, 2)) return;
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let out: Str.String;
    H.start(&out, req, "Suppliers", c.rank, c.username.cstr(), c.csrf.cstr());
    out.append("<table><tr><th>Name</th><th>Phone</th><th>Email</th><th class=\"num\">Batches received</th><th></th></tr>");
    db.lock();
    if (db.prepare("SELECT s.id, s.name, s.phone, s.email, (SELECT COUNT(*) FROM batches b WHERE b.supplier_id = s.id) FROM suppliers s ORDER BY s.name", &st)) {
        while (st.step() == SQ.ROW) {
            out.append("<tr>");
            H.td(&out, st.colText(1)); H.td(&out, st.colText(2)); H.td(&out, st.colText(3)); H.tdI(&out, st.colInt(4));
            out.append("<td>");
            let e: Str.String;
            e.append("/suppliers/"); e.appendInt(st.colInt(0)); e.append("/edit");
            H.link(&out, e.cstr(), "Edit");
            e.free();
            out.append("</td></tr>");
        }
        st.finalize();
    }
    db.unlock();
    out.append("</table><h2>Add supplier</h2>");
    supplierFields(&out, &c, "/suppliers/new", "", "", "", "Add supplier");
    H.finish(&out);
    res.html(out.cstr());
    out.free();
    A.ctxFree(&c);
}

// returns an error message, or nullptr when the fields are acceptable
function checkSupplier(f: FM.Form*) => char* {
    if (!H.has(f.get("name"))) return "Supplier name is required.";
    if (CStr.strlen(f.get("name")) > 80) return "Name is too long (80 characters at most).";
    if (CStr.strlen(f.get("phone")) > 30) return "Phone is too long (30 characters at most).";
    if (CStr.strlen(f.get("email")) > 80) return "Email is too long (80 characters at most).";
    return nullptr;
}

function supplierNewPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!A.needPost(req, res, &c, &f, 2)) return;
    let db: SQ.Db* = D.handle();
    let err: char* = checkSupplier(&f);
    if (err == nullptr) {
        let st: SQ.Stmt;
        let ok: bool = false;
        db.lock();
        if (db.prepare("INSERT INTO suppliers(name, phone, email) VALUES(?, ?, ?)", &st)) {
            st.bindText(1, f.get("name")); st.bindText(2, f.get("phone")); st.bindText(3, f.get("email"));
            ok = st.step() == SQ.DONE;
            st.finalize();
        }
        db.unlock();
        if (!ok) err = "Could not save the supplier.";
    }
    if (err != nullptr) H.redirectMsg(res, "/suppliers", "err", err);
    else H.redirectMsg(res, "/suppliers", "ok", "Supplier added.");
    A.release(&c, &f);
}

function supplierEditPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (!A.need(req, res, &c, 2)) return;
    let db: SQ.Db* = D.handle();
    let id: i64 = 0;
    if (!FM.idParam(req, "id", &id)) { H.redirectMsg(res, "/suppliers", "err", "Unknown supplier."); A.ctxFree(&c); return; }
    let st: SQ.Stmt;
    let out: Str.String;
    let found: bool = false;
    H.start(&out, req, "Edit supplier", c.rank, c.username.cstr(), c.csrf.cstr());
    db.lock();
    if (db.prepare("SELECT name, phone, email FROM suppliers WHERE id = ?", &st)) {
        st.bindInt(1, id);
        if (st.step() == SQ.ROW) {
            found = true;
            let action: Str.String;
            action.append("/suppliers/"); action.appendInt(id); action.append("/edit");
            supplierFields(&out, &c, action.cstr(), st.colText(0), st.colText(1), st.colText(2), "Save changes");
            action.free();
        }
        st.finalize();
    }
    db.unlock();
    if (!found) out.append("<p>That supplier does not exist.</p>");
    out.append("<p>");
    H.link(&out, "/suppliers", "Back to suppliers");
    out.append("</p>");
    H.finish(&out);
    res.html(out.cstr());
    out.free();
    A.ctxFree(&c);
}

function supplierEditPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!A.needPost(req, res, &c, &f, 2)) return;
    let db: SQ.Db* = D.handle();
    let id: i64 = 0;
    let err: char* = nullptr;
    if (!FM.idParam(req, "id", &id)) err = "Unknown supplier.";
    else err = checkSupplier(&f);
    if (err == nullptr) {
        let st: SQ.Stmt;
        let ok: bool = false;
        db.lock();
        if (db.prepare("UPDATE suppliers SET name = ?, phone = ?, email = ? WHERE id = ?", &st)) {
            st.bindText(1, f.get("name")); st.bindText(2, f.get("phone")); st.bindText(3, f.get("email")); st.bindInt(4, id);
            ok = st.step() == SQ.DONE;
            st.finalize();
        }
        db.unlock();
        if (!ok) err = "Could not save the supplier.";
    }
    if (err != nullptr) H.redirectMsg(res, "/suppliers", "err", err);
    else H.redirectMsg(res, "/suppliers", "ok", "Supplier updated.");
    A.release(&c, &f);
}
