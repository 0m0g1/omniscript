module C = import "standard/1/Canvas.os";
module UI = import "standard/1/Ui.os";
module TB = import "standard/1/TitleBar.os";

let app: C.Canvas;
app.init();
let win = app.createWindow("Title bar demo", 800, 500);
let ui: UI.Ui;
ui.init(win);
let root: UI.Node* = ui.root();
root.style("background-color: #111118; color: #e8e8f0;");

let bar: TB.TitleBar;
bar.init(&ui, win, root, "OMNI");            // first child of root
let mine: UI.Node* = bar.content.button("My button");
let status: UI.Node* = root.label("Drag the bar, double-click it, resize from every edge.");

let clicks: int = 0;
while (app.frame()) {
    ui.frame();
    bar.update();
    if (mine.pressed) { clicks = clicks + 1; status.setText(`My button: ${clicks}`); }
    app.present();
}
ui.destroy();
app.quit();
