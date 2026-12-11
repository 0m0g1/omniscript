// tui_test.os : render-only check of the terminal backend. Use a terminal at least 80x26 with ANSI colour support.
module UI = import "standard/1/Ui.os";
module Console = import "standard/1/Console.os";

let ui: UI.Ui;
ui.initTui(80, 24);

ui.addCss(".bar { background-color: #23233a; color: #8FA8FF; font-weight: bold; padding: 0px 8px; }");
ui.addCss(".panel { border: 1px solid #5B7CFA; padding: 8px; margin: 8px 0px; }");
ui.addCss(".btn { background-color: #5B7CFA; color: #ffffff; padding: 0px 16px; height: 24px; }");
ui.addCss(".half { background-color: rgba(255,0,0,0.5); padding: 0px 8px; }");
ui.addCss(".solid { background-color: #ff0000; padding: 0px 8px; }");

let root: UI.Node* = ui.root();
let title: UI.Node* = root.box();
title.setAttr("class", "bar");
title.addText("1. Title bar: bold blue on a dark strip");

let panel: UI.Node* = root.box();
panel.setAttr("class", "panel");
panel.label("2. Bordered panel: all four sides intact");

let r: UI.Node* = root.row();
r.style("gap: 16px; align-items: center;");
let b: UI.Node* = r.button("OK");
b.setAttr("class", "btn");
r.label("3. 'OK' sits on the middle row of 3");

let r2: UI.Node* = root.row();
r2.style("gap: 8px; margin-top: 8px;");
let s1: UI.Node* = r2.label("4. solid red");
s1.setAttr("class", "solid");
let s2: UI.Node* = r2.label("half red (darker)");
s2.setAttr("class", "half");

root.box().addText("5. Password (must show stars):");
let pw: UI.Node* = root.box().password();
pw.setValue("secret");

root.box().addText("6. Checkbox and progress bar at 60%:");
let cb: UI.Node* = root.box().checkbox(" remember me");
cb.setChecked(true);
root.box().progress(0.6);

ui.frame();
Console.log(ui.tuiText());
ui.destroy();
