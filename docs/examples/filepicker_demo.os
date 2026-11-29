// filepicker_demo.os -- run:  Osengine.exe docs\examples\filepicker\filepicker_demo.os
// FilePicker.os goes in standard\1\ (next to Dialogs.os).
module C  = import "standard/1/Canvas.os";
module UI = import "standard/1/Ui.os";
module FP = import "standard/1/FilePicker.os";

let app: C.Canvas;
app.init();
let win = app.createWindow("File picker demo", 800, 500);
let ui: UI.Ui;
ui.init(win);
let root: UI.Node* = ui.root();
let bar: UI.Node* = root.row();
bar.gap = 8.0;  bar.padding = 10.0;
let openBtn: UI.Node* = bar.button("Open file...");
let dirBtn: UI.Node* = bar.button("Pick folder...");
let out: UI.Node* = root.label("nothing chosen yet");
let fp: FP.FilePicker;
fp.init(root);

while (app.frame()) {
    ui.frame();
    fp.update();
    fp.fit(win.width(), win.height());
    if (!fp.active) {
        if (openBtn.pressed) fp.open("C:/", false, "");
        if (dirBtn.pressed) fp.open("C:/", true, "");
    }
    if (fp.done) {
        fp.done = false;
        if (fp.result == "") out.setText("cancelled"); else out.setText(`chosen: ${fp.result}`);
    }
    app.present();
}
ui.destroy();
app.quit();
