// tasks.os - a small to-do app on Canvas. The same file runs on Windows and Linux.
//   type + Enter   add a task          click a task   toggle done
//   click x        remove it           Clear done     remove finished tasks
//   Backspace      edit the input      Esc            quit
module C = import "standard/1/Canvas.os";
module L = import "standard/1/List.os";
module CMem = import "standard/1/c/mem.os";

let MAXLEN: int = 40;
let ROW: float = 36.0;

struct Task {
    text: char*;
    done: bool;
}

function copyText(src: char*, n: int) => char* {
    let out = CMem.malloc((n + 1) as u64) as char*;
    CMem.memcpy(out as void*, src as void*, n as u64);
    out[n] = 0 as char;
    return out;
}

function inRect(px: float, py: float, x: float, y: float, w: float, h: float) => bool {
    return px >= x && px <= x + w && py >= y && py <= y + h;
}

function main() => int {
    let app: C.Canvas;
    if (!app.init()) return 1;
    let win: C.Win* = app.createWindow("OmniScript - Tasks", 640, 520);
    if (win == nullptr) { app.quit(); return 2; }
    let pen: C.Pen2D* = win.context2d();

    let tasks: L.List<Task>;
    let input = CMem.malloc((MAXLEN + 1) as u64) as char*;
    let n: int = 0;
    input[0] = 0 as char;

    while (app.frame()) {
        let w: float = win.width() as float;
        let h: float = win.height() as float;

        // ---- keyboard ----
        if (win.keyPressed(256)) win.close();
        let typed: char* = win.typedText();
        let k: int = 0;
        while (typed[k] as int != 0) {
            if (n < MAXLEN) { input[n] = typed[k]; n = n + 1; input[n] = 0 as char; }
            k = k + 1;
        }
        if (win.backspace() && n > 0) { n = n - 1; input[n] = 0 as char; }
        if (win.keyPressed(257) && n > 0) {
            let t: Task;
            t.text = copyText(input, n);
            t.done = false;
            tasks.push(t);
            n = 0;
            input[0] = 0 as char;
        }

        // ---- draw ----
        pen.clear(0.08, 0.09, 0.12, 1.0);
        pen.text(20.0, 18.0, "Tasks", 0xFFFFFFFF);

        pen.fillRoundRect(20.0, 44.0, w - 40.0, 34.0, 6.0, 0x1E2230FF);
        pen.strokeRoundRect(20.0, 44.0, w - 40.0, 34.0, 6.0, 1.0, 0x56628FFF);
        if (n == 0) pen.text(32.0, 54.0, "Type a task and press Enter", 0x777F99FF);
        else pen.text(32.0, 54.0, input, 0xFFFFFFFF);

        let done: int = 0;
        let remove: int = -1;
        let i: int = 0;
        while (i < tasks.len as int) {
            let t: Task = tasks.data[i];
            let y: float = 92.0 + (i as float) * ROW;
            let overX: bool = inRect(win.mx, win.my, w - 56.0, y, 36.0, 30.0);
            let overRow: bool = inRect(win.mx, win.my, 20.0, y, w - 76.0, 30.0);
            if (win.mousePressed() && overX) remove = i;
            if (win.mousePressed() && overRow) { t.done = !t.done; tasks.data[i] = t; }

            let back: u32 = 0x1A1E2AFF;
            if (overRow) back = 0x262C3EFF;
            pen.fillRoundRect(20.0, y, w - 40.0, 30.0, 6.0, back);
            pen.strokeRoundRect(30.0, y + 7.0, 16.0, 16.0, 3.0, 1.0, 0x8892BBFF);
            if (t.done) {
                pen.fillRoundRect(33.0, y + 10.0, 10.0, 10.0, 2.0, 0x55DD77FF);
                pen.text(58.0, y + 8.0, t.text, 0x777F99FF);
                pen.line(58.0, y + 15.0, 58.0 + pen.textWidth(t.text, 1.0), y + 15.0, 1.0, 0x777F99FF);
                done = done + 1;
            } else {
                pen.text(58.0, y + 8.0, t.text, 0xFFFFFFFF);
            }
            let xCol: u32 = 0x777F99FF;
            if (overX) xCol = 0xFF5555FF;
            pen.text(w - 42.0, y + 8.0, "x", xCol);
            i = i + 1;
        }
        if (remove >= 0) {
            CMem.free(tasks.data[remove].text as void*);
            tasks.removeAt(remove as u64);
        }

        // ---- footer ----
        let total: int = tasks.len as int;
        pen.fillRoundRect(20.0, h - 74.0, w - 40.0, 8.0, 4.0, 0x1E2230FF);
        if (total > 0 && done > 0)
            pen.fillRoundRect(20.0, h - 74.0, (w - 40.0) * (done as float) / (total as float), 8.0, 4.0, 0x55DD77FF);
        pen.text(20.0, h - 34.0, `${done} of ${total} done`, 0xCCCCCCFF);

        let overClear: bool = inRect(win.mx, win.my, w - 140.0, h - 46.0, 120.0, 32.0);
        let btn: u32 = 0x3A4260FF;
        if (overClear) btn = 0x56628FFF;
        pen.fillRoundRect(w - 140.0, h - 46.0, 120.0, 32.0, 6.0, btn);
        pen.text(w - 122.0, h - 37.0, "Clear done", 0xFFFFFFFF);
        if (win.mousePressed() && overClear) {
            let j: int = tasks.len as int - 1;
            while (j >= 0) {
                if (tasks.data[j].done) {
                    CMem.free(tasks.data[j].text as void*);
                    tasks.removeAt(j as u64);
                }
                j = j - 1;
            }
        }

        app.present();
    }

    let i: int = 0;
    while (i < tasks.len as int) { CMem.free(tasks.data[i].text as void*); i = i + 1; }
    CMem.free(input as void*);
    app.quit();
    return 0;
}
