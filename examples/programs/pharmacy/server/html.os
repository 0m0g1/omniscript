// pharmacy/server/html.os -- page skeleton and small HTML helpers. Everything printed goes through esc().
module Str = import "standard/1/String.os";
module HS = import "standard/1/HttpServer.os";
module Text = import "standard/1/Text.os";
module F = import "pharmacy/server/fmt.os";
module CStr = import "standard/1/c/string.os";
module Fs = import "standard/1/fs.os";
module CFG = import "pharmacy/server/config.os";

function esc(s: char*, out: Str.String*) => void {
    let i: u64 = 0;
    while ((s[i] as int) != 0) {
        let c: int = s[i] as int;
        if (c == 38) out.append("&amp;");
        else if (c == 60) out.append("&lt;");
        else if (c == 62) out.append("&gt;");
        else if (c == 34) out.append("&quot;");
        else if (c == 39) out.append("&#39;");
        else out.appendChar(s[i]);
        i = i + 1;
    }
}

function has(s: char*) => bool { return (s[0] as int) != 0; }

function csrf(out: Str.String*, token: char*) => void {
    out.append("<input type=\"hidden\" name=\"csrf\" value=\"");
    esc(token, out);
    out.append("\">");
}

function link(out: Str.String*, href: char*, label: char*) => void {
    out.append("<a href=\"");
    esc(href, out);
    out.append("\">");
    esc(label, out);
    out.append("</a>");
}

// ---- images: every picture is optional. A missing file is skipped, so the site works before the images are added. ----
// true when static/<rel> exists on disk
function staticExists(rel: char*) => bool {
    let p: Str.String;
    p.append(CFG.STATIC_DIR);
    p.append("/");
    p.append(rel);
    let size: u64 = 0;
    let ok: bool = Fs.fileSize(p.cstr(), &size);
    p.free();
    return ok;
}

// <img> for static/<rel> when the file exists; returns false (and prints nothing) when it does not
function img(out: Str.String*, rel: char*, cls: char*, alt: char*) => bool {
    if (!staticExists(rel)) return false;
    out.append("<img class=\"");
    out.append(cls);
    out.append("\" src=\"/static/");
    out.append(rel);
    out.append("\" alt=\"");
    esc(alt, out);
    out.append("\">");
    return true;
}

// "Gastrointestinal" -> "gastrointestinal": lowercase letters and digits only
function catSlug(cat: char*, out: Str.String*) => void {
    let i: u64 = 0;
    while ((cat[i] as int) != 0) {
        let c: int = cat[i] as int;
        if (c >= 65 && c <= 90) out.appendChar((c + 32) as char);
        else if ((c >= 97 && c <= 122) || (c >= 48 && c <= 57)) out.appendChar(cat[i]);
        i = i + 1;
    }
}

// picture for a drug category: img/cat/<category>.jpg, else img/cat/default.jpg, else nothing
function drugThumb(out: Str.String*, category: char*, cls: char*) => void {
    let rel: Str.String;
    rel.append("img/cat/");
    catSlug(category, &rel);
    rel.append(".jpg");
    if (!img(out, rel.cstr(), cls, category)) img(out, "img/cat/default.jpg", cls, "Drug");
    rel.free();
}

// <span class="badge KIND">text</span>   KIND: ok | low | out | info
function badge(out: Str.String*, kind: char*, text: char*) => void {
    out.append("<span class=\"badge ");
    out.append(kind);
    out.append("\">");
    esc(text, out);
    out.append("</span>");
}

// stock badge for a drug: out of stock, at/below its reorder level, or fine
function stockBadge(out: Str.String*, onhand: i64, reorder: i64) => void {
    if (onhand <= 0) badge(out, "out", "Out of stock");
    else if (onhand <= reorder) badge(out, "low", "Low");
    else badge(out, "ok", "In stock");
}

// which nav entry a page title belongs to (report sub-pages light up Reports)
function navGroup(title: char*) => char* {
    if (CStr.strcmp(title, "Low stock") == 0 || CStr.strcmp(title, "Expiring stock") == 0 || CStr.strcmp(title, "Sales summary") == 0) return "Reports";
    if (CStr.strcmp(title, "Adjust stock") == 0) return "Stock movements";
    return title;
}

function navLink(out: Str.String*, href: char*, label: char*, group: char*) => void {
    out.append("<a");
    if (CStr.strcmp(label, group) == 0) out.append(" class=\"on\"");
    out.append(" href=\"");
    esc(href, out);
    out.append("\">");
    esc(label, out);
    out.append("</a>");
}

function td(out: Str.String*, s: char*) => void { out.append("<td>"); esc(s, out); out.append("</td>"); }
function tdI(out: Str.String*, v: i64) => void { out.append("<td class=\"num\">"); out.appendInt(v); out.append("</td>"); }
function tdM(out: Str.String*, cents: i64) => void { out.append("<td class=\"num\">"); F.money(cents, out); out.append("</td>"); }

function flashOf(out: Str.String*, req: HS.Request*) => void {
    let v: Str.String;
    if (req.queryParam("ok", &v)) { out.append("<div class=\"flash ok\">"); esc(v.cstr(), out); out.append("</div>"); }
    v.clear();
    if (req.queryParam("err", &v)) { out.append("<div class=\"flash err\">"); esc(v.cstr(), out); out.append("</div>"); }
    v.free();
}

// rank: 3 admin, 2 pharmacist, 1 cashier
function start(out: Str.String*, req: HS.Request*, title: char*, rank: int, username: char*, token: char*) => void {
    out.append("<!DOCTYPE html><html><head><meta charset=\"utf-8\"><title>");
    esc(title, out);
    out.append(" - Pharmacy</title><link rel=\"stylesheet\" href=\"/static/app.css\"></head><body>");
    let group: char* = navGroup(title);
    out.append("<div class=\"top\"><span class=\"brand\">");
    img(out, "img/logo.png", "logo", "");
    out.append("Pharmacy Manager</span><span class=\"nav\">");
    if (rank >= 1) navLink(out, "/", "Dashboard", group); else { navLink(out, "/", "Home", group); navLink(out, "/cart", "Cart", group); }
    if (rank >= 2) { navLink(out, "/drugs", "Drugs", group); navLink(out, "/stock/receive", "Receive stock", group); navLink(out, "/stock/movements", "Stock movements", group); }
    if (rank >= 1) { navLink(out, "/sales/new", "New sale", group); navLink(out, "/sales", "Sales", group); navLink(out, "/orders", "Orders", group); }
    if (rank >= 2) { navLink(out, "/suppliers", "Suppliers", group); navLink(out, "/reports", "Reports", group); }
    if (rank >= 3) navLink(out, "/users", "Users", group);
    out.append("</span><form class=\"who\" method=\"post\" action=\"/logout\">");
    navLink(out, "/account", username, group);
    out.append(" ");
    csrf(out, token);
    out.append("<button type=\"submit\">Log out</button></form></div><div class=\"page\"><h1>");
    esc(title, out);
    out.append("</h1>");
    flashOf(out, req);
}

function finish(out: Str.String*) => void { out.append("</div><div class=\"foot\">Pharmacy Manager</div></body></html>"); }

// 303 redirect to path?key=message
function redirectMsg(res: HS.Response*, path: char*, key: char*, msg: char*) => void {
    let u: Str.String;
    u.append(path);
    u.append("?");
    u.append(key);
    u.append("=");
    Text.urlEncode(msg, &u);
    res.redirect(u.cstr(), 303);
    u.free();
}
