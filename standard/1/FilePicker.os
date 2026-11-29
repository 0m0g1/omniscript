// standard/1/FilePicker.os -- a file / folder picker drawn with Ui nodes. Any OS, no DLLs.
// An app-level module (imports Ui, Fs, List), NOT part of Ui.os: Ui only talks to Canvas, so do not `include` this into Ui.os.
//   let fp: FP.FilePicker;   fp.init(ui.root());
//   fp.open("C:/dev", false, ".ch8");        // folder to start in, folderMode, optional file extension filter ("" = all files)
//   each frame, AFTER ui.frame():            fp.update();  fp.fit(win.width(), win.height());
//   if (fp.done) { use fp.result }           // result is the chosen path, or "" if cancelled; read it once, then fp.done = false
// Paths use "/" (Windows accepts it). Type a path in the box + Enter to jump anywhere (also how you reach another drive).
// UNTESTED: marked GUESS where I rely on Ui behaviour I have not seen (absolute positioning, flex column, button rows).
module UI = import "standard/1/Ui.os";
module Fs = import "standard/1/fs.os";
module L = import "standard/1/List.os";
module Str = import "standard/1/String.os";
module CMem = import "standard/1/c/mem.os";

let MAX_ROWS: int = 400;                 // rows created per folder (keeps layout fast)

function slen(s: char*) => int { let n: int = 0; while ((s[n] as int) != 0) n++; return n; }

function copyN(s: char*, n: int) => char* {
    let r: char* = CMem.malloc((n + 1) as u64) as char*;
    for (let i: int = 0; i < n; i++) r[i] = s[i];
    r[n] = 0 as char;
    return r;
}

// a + b + c as a new heap string (char* has no `+`; the caller owns the result)
function concat3(a: char*, b: char*, c: char*) => char* {
    let la: int = slen(a);
    let lb: int = slen(b);
    let lc: int = slen(c);
    let r: char* = CMem.malloc((la + lb + lc + 1) as u64) as char*;
    for (let i: int = 0; i < la; i++) r[i] = a[i];
    for (let i: int = 0; i < lb; i++) r[la + i] = b[i];
    for (let i: int = 0; i < lc; i++) r[la + lb + i] = c[i];
    r[la + lb + lc] = 0 as char;
    return r;
}

// "C:/a/b/" or "C:\a\b" -> "C:/a"; a drive root stays as it is
function parentOf(p: char*) => char* {
    let n: int = slen(p);
    while (n > 0 && ((p[n - 1] as int) == 47 || (p[n - 1] as int) == 92)) n--;       // drop trailing slashes
    let i: int = n - 1;
    while (i >= 0 && (p[i] as int) != 47 && (p[i] as int) != 92) i--;
    if (i <= 0) return copyN(p, slen(p));                                            // no parent
    if (i == 2 && (p[1] as int) == 58) return copyN(p, 3);                           // "C:/"
    return copyN(p, i);
}

function joinPath(dir: char*, name: char*) => char* {
    let n: int = slen(dir);
    let last: int = 0;
    if (n > 0) last = dir[n - 1] as int;
    if (last == 47 || last == 92) return concat3(dir, "", name);
    return concat3(dir, "/", name);
}

struct FilePicker {
    panel: UI.Node* = nullptr;
    title: UI.Node* = nullptr;
    pathBox: UI.Node* = nullptr;
    list: UI.Node* = nullptr;
    nameBox: UI.Node* = nullptr;
    upBtn: UI.Node* = nullptr;
    okBtn: UI.Node* = nullptr;
    cancelBtn: UI.Node* = nullptr;
    dir: char* = "";
    ext: char* = "";
    folderMode: bool = false;
    entries: L.List<Fs.Entry>;
    order: L.List<int>;                  // entry index shown at row k (folders first)
    active: bool = false;
    done: bool = false;
    result: char* = "";

    init(root: UI.Node*) => void {
        this.panel = root.box();
        // GUESS: position:absolute + z-index are honoured by the Ui cascade (the layout code references PS_ and zIndex)
        this.panel.style("position: absolute; left: 0px; top: 0px; z-index: 50; background-color: #1e1e26; padding: 10px; display: flex; flex-direction: column; gap: 6px;");
        this.title = this.panel.label("Open");
        let top: UI.Node* = this.panel.row();
        top.style("gap: 6px;");
        this.upBtn = top.button("Up");
        this.pathBox = top.input();
        this.pathBox.grow = 1.0;
        this.list = this.panel.box();
        this.list.style("overflow: auto; display: flex; flex-direction: column; background-color: #15151b;");
        let bot: UI.Node* = this.panel.row();
        bot.style("gap: 6px;");
        this.nameBox = bot.input();
        this.nameBox.grow = 1.0;
        this.okBtn = bot.button("Open");
        this.cancelBtn = bot.button("Cancel");
        this.panel.setAttr("hidden", "hidden");
    }

    // size the overlay to the window; call every frame
    fit(w: int, h: int) => void {
        if (!this.active) return;
        let wf: float = w as float;
        let hf: float = h as float;
        if (this.panel.width != wf || this.panel.height != hf) {
            this.panel.width = wf;
            this.panel.height = hf;
            this.list.height = hf - 130.0;
            this.panel.dirty();
            this.list.dirty();
        }
    }

    open(startDir: char*, folderMode: bool, extFilter: char*) => void {
        this.folderMode = folderMode;
        this.ext = extFilter;
        this.done = false;
        this.result = "";
        this.active = true;
        this.title.setText(folderMode ? "Choose a folder" : "Choose a file");
        this.okBtn.setText(folderMode ? "Select this folder" : "Open");
        this.nameBox.setValue("");
        this.panel.removeAttr("hidden");
        this.panel.width = 0.0;                       // forces fit() to size it on the next frame
        this.load(startDir);
    }

    close() => void {
        this.active = false;
        this.panel.setAttr("hidden", "hidden");
        Fs.freeEntries(&this.entries);
        this.order.clear();
    }

    finish(path: char*) => void {
        this.result = path;
        this.done = true;
        this.close();
    }

    // rebuild the rows for a folder
    load(path: char*) => void {
        while (this.list.first != nullptr) {
            let c: UI.Node* = this.list.first;
            c.remove();
            c.destroy();
        }
        Fs.freeEntries(&this.entries);
        this.order.clear();
        this.dir = path;
        this.pathBox.setValue(path);
        if (!Fs.scan(path, &this.entries)) {
            this.list.label("(cannot read this folder)");
            return;
        }
        let n: int = this.entries.length() as int;
        let shown: int = 0;
        for (let pass: int = 0; pass < 2; pass++) {                  // pass 0: folders, pass 1: files
            for (let i: int = 0; i < n && shown < MAX_ROWS; i++) {
                let e: Fs.Entry* = this.entries.ptr(i as u64);
                let isDir: bool = e.isDir;
                if (isDir == (pass == 0)) {
                    let nm: char* = e.name.cstr();
                    if (pass == 1 && (this.folderMode || (slen(this.ext) > 0 && !e.name.endsWith(this.ext)))) continue;
                    if ((nm[0] as int) == 46 && ((nm[1] as int) == 0 || ((nm[1] as int) == 46 && (nm[2] as int) == 0))) continue;   // "." and ".."
                    this.list.button(isDir ? concat3("[", nm, "]") : nm);   // leaks one small string per folder row unless button() copies and you free it
                    this.order.push(i);
                    shown++;
                }
            }
        }
    }

    // call after ui.frame(): reads this frame's button presses
    update() => void {
        if (!this.active) return;
        if (this.cancelBtn.pressed) { this.finish(""); return; }
        if (this.upBtn.pressed) { this.load(parentOf(this.dir)); return; }
        if (this.pathBox.submitted) {                                   // typed path: folder = go there, file = choose it
            let t: char* = this.pathBox.getValue();
            if (Fs.isDirectory(t)) { this.load(t); return; }
            if (Fs.isFile(t) && !this.folderMode) { this.finish(t); return; }
        }
        let k: int = 0;
        let c: UI.Node* = this.list.firstEl();
        let hit: int = -1;
        while (c != nullptr) {
            if (c.pressed) hit = k;
            k++;
            c = c.nextEl();
        }
        if (hit >= 0 && hit < (this.order.length() as int)) {
            let e: Fs.Entry* = this.entries.ptr(this.order.at(hit as u64) as u64);
            let full: char* = joinPath(this.dir, e.name.cstr());
            if (e.isDir) { this.load(full); return; }
            this.nameBox.setValue(e.name.cstr());                       // single click selects the file
        }
        if (this.okBtn.pressed) {
            if (this.folderMode) { this.finish(this.dir); return; }
            let nm: char* = this.nameBox.getValue();
            if (slen(nm) > 0) this.finish(joinPath(this.dir, nm));
        }
    }
}
