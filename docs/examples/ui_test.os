// ui_test.os : manual layout / control test page. Run at a wide size, then drag the window narrow.
// Each section says what you should see.
module C = import "standard/1/Canvas.os";
module UI = import "standard/1/Ui.os";
module CMem = import "standard/1/c/mem.os";

function section(page: UI.Node*, title: char*, expect: char*) => UI.Node* {
    let s: UI.Node* = page.box();
    s.setAttr("class", "case");
    let t: UI.Node* = s.label(title);
    t.setAttr("class", "title");
    let e: UI.Node* = s.label(expect);
    e.setAttr("class", "expect");
    return s;
}

function mk(par: UI.Node*, text: char*, cls: char*) => UI.Node* {
    let b: UI.Node* = par.button(text);
    b.setAttr("class", cls);
    return b;
}

function tile(par: UI.Node*, text: char*, cls: char*) => UI.Node* {
    let n: UI.Node* = par.box();
    n.setAttr("class", cls);
    n.addText(text);
    return n;
}

let app: C.Canvas;
app.init();
let win = app.createWindow("Ui test page", 1000, 750);
let pen: C.Pen2D* = win.context2d();
let ui: UI.Ui;
ui.init(win);
UI.uiSetNativeInput(true);          // set to false to compare with the Pen2D text box

ui.addCss("input { background-color: #11111a; color: #e8e8f0; border: 1px solid #5a5a78; border-radius: 8px; padding: 4px 10px; }");
ui.addCss("input:focus { border-color: #8FA8FF; }");
ui.addCss(".page { overflow: auto; padding: 12px; }");
ui.addCss(".case { background-color: #1b1b27; border: 1px solid #34344c; padding: 10px; margin-bottom: 12px; }");
ui.addCss(".title { display: block; color: #8FA8FF; font-weight: bold; }");
ui.addCss(".expect { display: block; color: #9a9ab0; margin-bottom: 8px; }");
ui.addCss(".btn { background-color: #2a2a3d; color: #e8e8f0; border: 1px solid #5B7CFA; padding: 6px 12px; white-space: nowrap; }");
ui.addCss(".btn:hover { background-color: #3a3a58; }");
ui.addCss(".tall { height: 70px; }");
ui.addCss(".shrink { min-width: 0px; overflow: hidden; white-space: nowrap; background-color: #33334a; }");
ui.addCss(".tile { background-color: #33334a; padding: 6px; white-space: nowrap; }");
ui.addCss(".content { width: 200px; padding: 20px; border: 2px solid #d9689f; margin-bottom: 6px; }");
ui.addCss(".borderbox { box-sizing: border-box; }");
ui.addCss(".chip { background-color: #1f1f2e; color: #b8b8cc; border: 1px solid #34344c; padding: 6px 16px; }");
ui.addCss(".chip:hover { background-color: #2c2c42; }");
ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; }");
ui.addCss(".on:hover { background-color: #5B7CFA; }");
ui.addCss(".half { opacity: 0.5; }");
ui.addCss(".swatch { background-color: #ffffff; padding: 8px; }");
ui.addCss(".scroller { height: 90px; overflow: auto; background-color: #111118; }");

let root: UI.Node* = ui.root();
root.style("background-color: #111118; color: #e8e8f0;");
let page: UI.Node* = root.box();
page.setAttr("class", "page");

// 1
let s1: UI.Node* = section(page, "1. Shrinking title", "Narrow: title clips. Both buttons stay on screen, same height as before.");
let r1: UI.Node* = s1.row();
r1.style("align-items: center; gap: 8px;");
let longT: UI.Node* = tile(r1, "A very long game title that must be clipped when the window gets narrow, not push buttons away", "shrink");
mk(r1, "Pause", "btn");
mk(r1, "Reset", "btn");

// 2
let s2: UI.Node* = section(page, "2. Nested flex rows", "Left group and right group on one line; spare space between them.");
let r2: UI.Node* = s2.row();
r2.style("gap: 8px; justify-content: space-between;");
let left: UI.Node* = r2.row();
left.style("gap: 4px;");
tile(left, "Left A", "tile");
tile(left, "Left B", "tile");
let right: UI.Node* = r2.row();
right.style("gap: 4px;");
tile(right, "Right A", "tile");
tile(right, "Right B", "tile");

// 3
let s3: UI.Node* = section(page, "3. Button centering", "Captions centred vertically in all three. First is 70px tall, third stretches to match the tile.");
let r3a: UI.Node* = s3.row();
r3a.style("gap: 8px; align-items: flex-start;");
mk(r3a, "Explicit height", "btn tall");
mk(r3a, "Natural height", "btn");
let r3b: UI.Node* = s3.row();
r3b.style("gap: 8px; margin-top: 8px;");
tile(r3b, "70px tile", "tile tall");
mk(r3b, "Stretched", "btn");

// 4
let s4: UI.Node* = section(page, "4. box-sizing", "Top box is 244px wide (200 + padding + border). Bottom box is 200px.");
tile(s4, "content-box", "content");
tile(s4, "border-box", "content borderbox");

// 5
let s5: UI.Node* = section(page, "5. Selected + hover", "Click a chip to select it. The selected chip stays blue under the mouse.");
let r5: UI.Node* = s5.row();
r5.style("gap: 8px;");
let chipA: UI.Node* = mk(r5, "Chip A", "chip on");
let chipB: UI.Node* = mk(r5, "Chip B", "chip");

// 6: a solid red 16x16 image
let px: u8* = CMem.malloc(1024) as u8*;
let i: int = 0;
while (i < 256) {
    px[i * 4] = 255 as u8;
    px[i * 4 + 1] = 0 as u8;
    px[i * 4 + 2] = 0 as u8;
    px[i * 4 + 3] = 255 as u8;
    i = i + 1;
}
let red: u32 = pen.createImage(px, 16, 16);
let s6: UI.Node* = section(page, "6. Image opacity", "Left square solid red, right square pink (50% over white).");
let r6: UI.Node* = s6.row();
r6.setAttr("class", "swatch");
r6.style("gap: 8px;");
let imA: UI.Node* = r6.image(red as int, 16.0, 16.0);
imA.setStyle("width: 64px; height: 64px;");
let imB: UI.Node* = r6.image(red as int, 16.0, 16.0);
imB.setStyle("width: 64px; height: 64px;");
imB.setAttr("class", "half");

// 7
let s7: UI.Node* = section(page, "7. Text input", "Rounded; blue border on focus. Type, Backspace/Delete, arrows, Home/End, hold a key, type past the end. No paste yet.");
let r7: UI.Node* = s7.row();
r7.style("gap: 8px; align-items: center;");
let field: UI.Node* = r7.input();
field.setStyle("width: 300px;");
field.setAttr("placeholder", "Search games...");
let swapB: UI.Node* = mk(r7, "Switch type", "btn");
let hideB: UI.Node* = mk(r7, "Hide / show", "btn");
let echo: UI.Node* = s7.label("value: ");
let r7b: UI.Node* = s7.row();
r7b.style("margin-top: 8px;");
let copySrc: UI.Node* = r7b.label("Enter in the input counts here: 0");

// 8
let s8: UI.Node* = section(page, "8. Dropdown over an input", "Open the list: it must stay readable over the input below. Input returns on close.");
let sel: UI.Node* = s8.select("Red|Green|Blue|Yellow");
sel.setStyle("width: 200px;");
let under: UI.Node* = s8.box().input();
under.setStyle("width: 200px;");

// 9
let s9: UI.Node* = section(page, "9. Input in a scroll area", "With native input on, it is clipped at the edge of the dark area while scrolling.");
let sc: UI.Node* = s9.box();
sc.setAttr("class", "scroller");
tile(sc, "scroll me", "tile tall");
let inner: UI.Node* = sc.input();
inner.setStyle("width: 200px;");
tile(sc, "more content", "tile tall");

let enters: int = 0;
let isCheck: bool = false;
let isHidden: bool = false;
let lastH: int = 0;

while (app.frame()) {
    if (win.height() != lastH) {
        lastH = win.height();
        page.height = (lastH as float) - 24.0;     // minus the page padding
        page.dirty();
    }
    let wy: float = win.wheelY();
    if (wy != 0.0) { let moved: bool = ui.wheel(0.0 - wy * 60.0); }

    ui.frame();

    if (chipA.pressed) { chipA.setAttr("class", "chip on"); chipB.setAttr("class", "chip"); }
    if (chipB.pressed) { chipB.setAttr("class", "chip on"); chipA.setAttr("class", "chip"); }
    if (swapB.pressed) {
        isCheck = !isCheck;
        if (isCheck) field.setAttr("type", "checkbox"); else field.setAttr("type", "text");
    }
    if (hideB.pressed) {
        isHidden = !isHidden;
        if (isHidden) field.setAttr("hidden", "hidden"); else field.removeAttr("hidden");
    }
    if (field.changed && !isCheck) echo.setText(`value: ${field.getValue()}`);

    if (field.submitted) { enters = enters + 1; copySrc.setText(`Enter in the input counts here: ${enters}`); }

    app.present();
}
ui.destroy();
app.quit();
