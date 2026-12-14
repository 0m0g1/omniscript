// pharmacy/server/pages_orders.os -- customer cart and orders; staff order list.
// An order is a request to collect: it takes no payment and moves no stock. Staff ring it up under New sale.
module Str = import "standard/1/String.os";
module SQ = import "standard/1/Sqlite.os";
module HS = import "standard/1/HttpServer.os";
module CStr = import "standard/1/c/string.os";
module H = import "pharmacy/server/html.os";
module A = import "pharmacy/server/auth.os";
module D = import "pharmacy/server/db.os";
module FM = import "pharmacy/server/forms.os";
module F = import "pharmacy/server/fmt.os";

// customers only (rank 0): staff carts belong to the New sale page
function customerPost(req: HS.Request*, res: HS.Response*, c: A.Ctx*, f: FM.Form*) => bool {
    if (!A.needPost(req, res, c, f, 0)) return false;
    if (c.rank != 0) { A.forbidden(res); A.release(c, f); return false; }
    return true;
}

function cartAddPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!customerPost(req, res, &c, &f)) return;
    let db: SQ.Db* = D.handle();
    let drug: i64 = 0; let qty: i64 = 0;
    let ok: bool = F.parseInt(f.get("drug"), &drug) && F.parseInt(f.get("qty"), &qty) && qty >= 1 && qty <= 100;
    if (ok) {
        db.lock();
        ok = D.onHand(drug) >= qty && D.cartAdd(c.userId, drug, qty);
        db.unlock();
    }
    if (ok) H.redirectMsg(res, "/cart", "ok", "Added to your cart.");
    else H.redirectMsg(res, "/", "err", "Choose a quantity from 1 to 100 that we have in stock.");
    A.release(&c, &f);
}

function cartRemovePost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!customerPost(req, res, &c, &f)) return;
    let db: SQ.Db* = D.handle();
    let drug: i64 = 0;
    if (F.parseInt(f.get("drug"), &drug)) { db.lock(); D.cartRemove(c.userId, drug); db.unlock(); }
    res.redirect("/cart", 303);
    A.release(&c, &f);
}

function cartPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (!A.need(req, res, &c, 0)) return;
    if (c.rank != 0) { res.redirect("/sales/new", 303); A.ctxFree(&c); return; }
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let out: Str.String;
    let total: i64 = 0;
    H.start(&out, req, "Cart", c.rank, c.username.cstr(), c.csrf.cstr());
    out.append("<table><tr><th>Medicine</th><th class=\"num\">Qty</th><th class=\"num\">Total</th><th></th></tr>");
    db.lock();
    if (db.prepare("SELECT c.drug_id, d.name, c.qty, d.price_cents FROM cart c JOIN drugs d ON d.id = c.drug_id WHERE c.user_id = ? AND d.active = 1 ORDER BY d.name", &st)) {
        st.bindInt(1, c.userId);
        while (st.step() == SQ.ROW) {
            total = total + st.colInt(2) * st.colInt(3);
            out.append("<tr>"); H.td(&out, st.colText(1)); H.tdI(&out, st.colInt(2)); H.tdM(&out, st.colInt(2) * st.colInt(3));
            out.append("<td><form method=\"post\" action=\"/cart/remove\">");
            H.csrf(&out, c.csrf.cstr());
            out.append("<input type=\"hidden\" name=\"drug\" value=\""); out.appendInt(st.colInt(0));
            out.append("\"><button type=\"submit\">Remove</button></form></td></tr>");
        }
        st.finalize();
    }
    out.append("<tr class=\"total\"><td colspan=\"2\">Total</td>"); H.tdM(&out, total);
    out.append("<td></td></tr></table><p>Pay when you collect. Our pharmacist will ask for a prescription where one is needed.</p>");
    out.append("<form method=\"post\" action=\"/order\">"); H.csrf(&out, c.csrf.cstr());
    out.append("<button type=\"submit\">Place order</button></form>");
    out.append("<h2>Your orders</h2><table><tr><th>#</th><th>When</th><th>Status</th><th class=\"num\">Total</th></tr>");
    if (db.prepare("SELECT id, created_at, status, total_cents FROM orders WHERE user_id = ? ORDER BY id DESC LIMIT 20", &st)) {
        st.bindInt(1, c.userId);
        while (st.step() == SQ.ROW) {
            out.append("<tr>"); H.tdI(&out, st.colInt(0)); H.td(&out, st.colText(1)); H.td(&out, st.colText(2)); H.tdM(&out, st.colInt(3)); out.append("</tr>");
        }
        st.finalize();
    }
    db.unlock();
    out.append("</table>");
    H.finish(&out);
    res.html(out.cstr());
    out.free();
    A.ctxFree(&c);
}

// run one statement with the user id and (optionally) the order id
function run(sql: char*, a: i64, b: i64, two: bool) => bool {
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let ok: bool = false;
    if (db.prepare(sql, &st)) {
        st.bindInt(1, a);
        if (two) st.bindInt(2, b);
        ok = st.step() == SQ.DONE;
        st.finalize();
    }
    return ok;
}

function orderPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!customerPost(req, res, &c, &f)) return;
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let lines: i64 = 0;
    let short: i64 = 0;
    let ok: bool = false;
    db.lock();
    if (db.prepare("SELECT c.drug_id, c.qty FROM cart c JOIN drugs d ON d.id = c.drug_id WHERE c.user_id = ? AND d.active = 1", &st)) {
        st.bindInt(1, c.userId);
        while (st.step() == SQ.ROW) {
            lines = lines + 1;
            if (D.onHand(st.colInt(0)) < st.colInt(1)) short = short + 1;
        }
        st.finalize();
    }
    if (lines > 0 && short == 0) {
        db.begin();
        ok = run("INSERT INTO orders(user_id) VALUES(?)", c.userId, 0 as i64, false);
        let id: i64 = db.lastId();
        if (ok) ok = run("INSERT INTO order_items(order_id, drug_id, qty, unit_cents) SELECT ?2, c.drug_id, c.qty, d.price_cents FROM cart c JOIN drugs d ON d.id = c.drug_id WHERE c.user_id = ?1 AND d.active = 1", c.userId, id, true);
        if (ok) ok = run("UPDATE orders SET total_cents = (SELECT SUM(qty * unit_cents) FROM order_items WHERE order_id = ?1) WHERE id = ?1", id, 0 as i64, false);
        if (ok) { db.commit(); D.cartClear(c.userId); } else db.rollback();
    }
    db.unlock();
    if (ok) H.redirectMsg(res, "/cart", "ok", "Order placed.");
    else H.redirectMsg(res, "/cart", "err", "Could not place the order. Your cart may be empty, or an item has run short.");
    A.release(&c, &f);
}

function ordersPage(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    if (!A.need(req, res, &c, 1)) return;
    let db: SQ.Db* = D.handle();
    let st: SQ.Stmt;
    let out: Str.String;
    H.start(&out, req, "Orders", c.rank, c.username.cstr(), c.csrf.cstr());
    out.append("<table><tr><th>#</th><th>When</th><th>Customer</th><th>Items</th><th class=\"num\">Total</th><th></th><th></th></tr>");
    db.lock();
    if (db.prepare("SELECT o.id, o.created_at, u.full_name, (SELECT group_concat(d.name || ' x' || i.qty, ', ') FROM order_items i JOIN drugs d ON d.id = i.drug_id WHERE i.order_id = o.id), o.total_cents FROM orders o JOIN users u ON u.id = o.user_id WHERE o.status = 'new' ORDER BY o.id", &st)) {
        while (st.step() == SQ.ROW) {
            out.append("<tr>"); H.tdI(&out, st.colInt(0)); H.td(&out, st.colText(1)); H.td(&out, st.colText(2)); H.td(&out, st.colText(3)); H.tdM(&out, st.colInt(4));
            let i: int = 0;
            while (i < 2) {
                out.append("<td><form method=\"post\" action=\"/orders/"); out.appendInt(st.colInt(0)); out.append("\">");
                H.csrf(&out, c.csrf.cstr());
                if (i == 0) out.append("<input type=\"hidden\" name=\"status\" value=\"collected\"><button type=\"submit\">Collected</button></form></td>");
                else out.append("<input type=\"hidden\" name=\"status\" value=\"cancelled\"><button type=\"submit\" class=\"danger\">Cancel</button></form></td>");
                i = i + 1;
            }
            out.append("</tr>");
        }
        st.finalize();
    }
    db.unlock();
    out.append("</table><p class=\"muted\">Ring up collected items under New sale so stock is updated.</p>");
    H.finish(&out);
    res.html(out.cstr());
    out.free();
    A.ctxFree(&c);
}

function orderStatusPost(req: HS.Request*, res: HS.Response*) => void {
    let c: A.Ctx;
    let f: FM.Form;
    if (!A.needPost(req, res, &c, &f, 1)) return;
    let db: SQ.Db* = D.handle();
    let id: i64 = 0;
    if (FM.idParam(req, "id", &id)) {
        db.lock();
        if (CStr.strcmp(f.get("status"), "collected") == 0) run("UPDATE orders SET status = 'collected' WHERE id = ? AND status = 'new'", id, 0 as i64, false);
        else if (CStr.strcmp(f.get("status"), "cancelled") == 0) run("UPDATE orders SET status = 'cancelled' WHERE id = ? AND status = 'new'", id, 0 as i64, false);
        db.unlock();
    }
    res.redirect("/orders", 303);
    A.release(&c, &f);
}
