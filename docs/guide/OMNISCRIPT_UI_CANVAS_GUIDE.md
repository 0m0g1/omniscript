# OmniScript Canvas + Ui guide (v7, compact)
Companion: `OMNISCRIPT_SYNTAX_GUIDE.md`. Everything below has been run (Omni Handheld `gameboy.os` v13..v25, `ui_test.os`, `tui_test.os`) unless it is in `OMNISCRIPT_UI_TODO.txt`. Colours: `0xRRGGBBAA` in code, `#rrggbb` in CSS.

## 1. Rules (read before writing Ui code)
- Every visible node gets a class. Unstyled = default look. One `addCss` design system (section 6) at the top of `main`, page background on `root`.
- 3 text levels (title / body / dim), one accent colour, cards or grids instead of full-width flat rows, `white-space: nowrap; overflow: hidden` on titles in fixed boxes.
- Toggle state with `setAttr("class"/"hidden")`, `setText`, `setValue`; never rebuild nodes per frame. Pool lists (images <= 64) and rebind on change.
- Use `pen.*` only for what Ui cannot do (emulator picture, toast). Never align pen drawing to Ui nodes by guessed coordinates.
- Layout from `win.width()/height()` each frame (works at 800x600 and 1920x1080).

## 2. CSS
Supported properties (others are silently ignored):
```
font-size display position color background-color background font-weight text-align text-decoration line-height white-space
width height min/max-width/height margin* padding* box-shadow text-shadow border* border-radius box-sizing overflow* opacity
visibility z-index top right bottom left inset flex-direction flex-grow flex-shrink flex-basis flex gap align-items align-self
justify-content cursor user-select transition outline background-image background-size aspect-ratio transform filter
```
- Selectors: class, combined classes, tag (`input`, `button:hover`), `:hover`, `:active`, `:focus`. Equal specificity: later rule wins. `:hover` adds specificity (`.chip:hover` beats `.on`: add `.on:hover`). Inline `setStyle` beats classes. Class changes REPLACE the whole class string.
- Works: colours, 1-2px borders, radius (incl. per-corner), padding, gap, opacity, `box-sizing` content/border, `overflow: hidden/auto`, `position: absolute`, `z-index`, box-shadow (blur approximated), `linear-gradient` (vertical `180deg` / horizontal `90deg` only, ignores radius: use on square bars/panels).
- `width`/`height` exclude padding and border (a 56x50 button with 8px padding is 74 tall): use `padding: 0px` on pad buttons or subtract.
- One 8x16 bitmap font scaled by `font-size/16` (multiples of 16 are crispest); `font-family`/italic have no effect; bold is drawn twice; no ellipsis.
- Flex row items shrink below content with `overflow` not visible or `min-width: 0px`. Rows stretch children: use `align-items: center` on toolbars.
- Global rules (`button {}`) restyle your own toolbar too; prefer classes.

## 3. Controls
- `label box row img button progress meter`: Ui-painted, full CSS (button is a styled box).
- `input` (default), `select`, checkbox, radio, range: Pen2D widgets drawn on top of the page: fixed theme colours, little CSS, not clipped by scroll areas. Input copy/paste with other programs works (printable ASCII); text survives hide/show.
- `win.setClipboard(s)`, `win.clipboardText()` (may be nullptr).

## 4. Interaction
- Read flags right after `ui.frame()`: `clicked` (true on ancestors too: test child buttons before the row), `pressed`, `changed`, `submitted`. Held: `hover`, `active`, `focus`. Hold-to-press: `n.active || (n.hover && win.mouseDown())`.
- Selected/active state = a class (`"card sel"`), not inline style. Keyboard highlight of an on-screen button: set its class from `win.keyDown`.
- App keys: `win.keyPressed(code)` (ignore while `input.focus`). GLFW codes: letters = uppercase ASCII, digits 48..57, 256 Esc, 257 Enter, 259 Backspace, 262 R, 263 L, 264 Down, 265 Up, 266 PgUp, 267 PgDn, 258 Tab, 301 F12. `typedText()` assumes a US layout.
- Lists: pool rows/cards, own `top` index, scroll with `win.wheelY()`. Dialogs (`D.openFile/saveFile/pickFolder`, `standard/1/Dialogs.os`, Windows) block the loop: call from a click handler.

## 5. Layout recipes
- App shell: `root` -> one `box` per screen, hide others with `hidden`. Header = `row()` with a class.
- Spacer: `let sp = row.box(); sp.grow = 1.0;`. Fixed card: `setStyle("width: 190px; height: 222px; padding: 10px;")`, `row.gap = 12.0`. Centered column: `[spacer grow][column 440px][spacer grow]`.
- Grid: pool of R explicit rows x C fixed-width cards, columns from `win.width()`, hide unused. Sugar fields (`gap padding grow width height`) set after the first frame need `n.dirty()`.
- Card image: `th = card.box(); th.setStyle("width:190px;height:140px;overflow:hidden;border-radius:10px;"); im = th.newChild("img"); im.imgId = id; im.imgW = w; im.imgH = h; im.setStyle(...); im.markStyle();`.

## 6. Design system (Omni dark; light variant in section 8)
Tokens: page `#111118`, bar `#181824`, card `#1b1b27`, card-hover `#26263a`, selected `#22223a`, border `#2a2a3d`, control border `#3d3d57`, text `#e8e8f0`, bright `#fff`, dim `#9a9ab0`, accent `#5B7CFA` / `#8FA8FF`. Radii: cards 14, controls 8-10, pills 16. Spacing 6-8, card padding 10, gap 12.
```omniscript
ui.addCss(".btn { background-color: #2a2a3d; color: #e8e8f0; border-radius: 10px; border: 1px solid #3d3d57; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }");
ui.addCss(".btn:hover { background-color: #3a3a58; border-color: #5B7CFA; }");
ui.addCss(".primary { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
ui.addCss(".chip { ... }");  ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; }");   // .on AFTER .chip
ui.addCss(".gcard { ... }"); ui.addCss(".sel { border-color: #8FA8FF; background-color: #22223a; }"); // .sel AFTER .gcard / platform borders
```
Helpers: `mkBtn(par, t)` = `par.button(t)` + class `btn`; `spacer(par, w, h)`; `padBtn(par, t, w, h, cls)` = exact-size button, `padding: 0px; line-height: <h>px; text-align: center`.

## 7. Custom title bar (`UI.TitleBar`, `standard/1/Ui/Controls/TitleBar.os`; mobile: `bar.setMobile(true)`, `bar.height()`)
```omniscript
let TB_H: int = 36;
let win = app.createWindow("App", 800, 620 + TB_H);        // keep the content area the same size
let bar: UI.TitleBar;
bar.init(&ui, win, root, "App");                            // first child of root; removes the OS frame
let tools: UI.Node* = bar.content.row();                    // your controls live in bar.content
// loop:  ui.frame();  bar.update();
```
- Classes `.tb .tb-title .tb-btn .tb-close`: restyle after `init`. Own controls: class with `padding: 3px 9px; font-size: 13px` to fit 36px, plus attribute `data-nodrag` (otherwise they start a window drag). Drag = move, double-click = maximize, edges resize (min 400x300).
- Height maths: `winH = win.height()` (pen coordinates), `wH = winH - TB_H` (Ui layout), every `pen.*` y adds `TB_H`.
- Handheld layout: `tools` holds one group per screen (library: search + Profile/Add/Scan; game: Library/Pause/Reset/Mute/Fast/Colour/Pad; profile: nothing), shown/hidden with `hidden`, plus a spacer and the theme button. At most one row sits under the bar.
- Fit a picture with an 8px margin (`areaW - 16`, `areaH - 16`): a bezel drawn at `oy - 6` otherwise spills into neighbouring panels.
- `win.setTitle()` changes only the taskbar text. Do not rely on OS snapping, snap menu or frame shadow.

## 8. Light / dark theme switch
Keep the whole stylesheet in one function in cascade order and re-add it with the other palette (later rules win). Do not call `ui.clearCss()` with a title bar (it drops TitleBar's defaults); the sheet grows per toggle.
```omniscript
function css2(ui: UI.Ui*, light: bool, d: char*, l: char*) => void { if (light) { ui.addCss(l); } else { ui.addCss(d); } }
function applyTheme(ui: UI.Ui*, root: UI.Node*, light: bool) => void {
    if (light) { root.style("background-color: #eceef5;"); } else { root.style("background-color: #111118;"); }
    css2(ui, light, ".btn { ...dark... }", ".btn { ...light... }");
    ui.addCss(".primary { ... }");                       // same in both
    css2(ui, light, ".tx { color: #ffffff; }", ".tx { color: #1b1b27; }");   // text roles .tx .dim .hl
}
```
- No theme colours in `setStyle`: give text a role class (`tx dim hl ph`) and surfaces a class (`thumb bar`). `pen.*` colours (bezel, toast) pick by `if (light)`.
- Icon without SVG: paint a `u8[24*24*4]` RGBA buffer with distance maths (AA: `clamp((r*r - d2)/(2*r) + 0.5)`), `pen.createImage`, show in an `img` node inside a box; on toggle `freeImage` + `createImage`. Sun in dark theme, moon in light.

## 9. Debug mode (app pattern)
Keep the engine quiet by default. A global `QDBG` in the core, a `setDebug(on)` method, `--debug` in `argv`, F12 (301) toggles at runtime, dump keys only act when on, a toast confirms.

## 10. Terminal (TUI) backend
Render-only: no keyboard/mouse reaches Ui (`initTui` skips Events). Same tree/CSS/layout drawn into a character grid.
```omniscript
let ui: UI.Ui;  ui.initTui(80, 24);  let root = ui.root();  root.label("Hello");
ui.frame();  Console.log(ui.tuiText());     // ANSI 24-bit; ui.tui.plainText() = no escapes
ui.destroy();
```
- Your loop: change nodes (`setText setValue setAttr scrollBy`), `ui.frame()`, print again; `tuiText()` homes the cursor but does not clear. Size is fixed at `initTui`.
- 8 CSS px = 1 cell: use multiples of 8; font size ignored; borders drawn with `- | +` (add `padding: 8px`); gradients become bands, radii ignored; bold/underline/strike yes, italic no; non-ASCII prints as spaces; images skipped; controls as text (`[x]`, `(o)`, `<--o-->`); select popup and context menu not painted. Title bar and native input do not apply.

## 11. Canvas reference
```omniscript
module C = import "standard/1/Canvas.os";
let app: C.Canvas;  if (!app.init()) { return 2; }
let win: C.Win* = app.createWindow("T", 640, 360);          // nullptr on failure; createWindowEx(.., api)
let pen: C.Pen2D* = win.context2d();
while (app.frame()) { if (win.isOpen) { /* ui.frame(); draw */ } app.present(); }   // draw overlays AFTER ui.frame()
app.quit();
```
- Win: `width() height() setTitle close() isOpen context2d() context3d() time (app.time())`; input `keyDown keyPressed keyRepeat shiftDown ctrlDown altDown typedText backspace mouseDown mousePressed mouseReleased rightDown rightPressed doubleClicked wheelX wheelY`; frame: `setDecorated setPos setSize minimize maximize restore isMaximized cursorScreen`.
- Pen2D (pixels, floats, colours u32): `clear(r,g,b,a) fillRect rect(x,y,w,h,thick,c) line circle fillTriangle text textScaled textWidth(s,scale) textHeight pushClip/popClip`.
- Images: `id = pen.createImage(rgba_ptr, w, h)` (0 = fail, max 64), `image(id,x,y,w,h)`, `imageTinted`, `imageFlipped`, `freeImage`. No update call: free + create. Per-frame emulator picture: `createImage` each frame, `freeImage` the previous.
- Pen3D: `init size clear camera light createCube createMesh draw drawTextured` + `mat*` helpers.
- Raw GLFW handle `win.win.h` for `c/glfw.os` calls. Windows live-resize: register glfw refresh + framebuffer-size callbacks that draw a frame (`win.beginFrame(); ui.frame(); win.endFrame()`, busy-guarded).

## 12. Ui reference
```omniscript
module UI = import "standard/1/Ui.os";                      // alias must be UI
let ui: UI.Ui;  ui.init(win);  let root: UI.Node* = ui.root();
// loop: ui.frame(); read flags; app.present();  end: ui.destroy();
```
- Build: `row() box() label(t) button(t) input() progress(v) select() newChild("img") panel()`; nodes are heap objects (never `let n: UI.Node;`). Never keep a `Node*` after `destroy()`.
- Content: `setText setValue/getValue setChecked setRange setDisabled setAttr/getAttr/hasAttr/removeAttr setInputType selIndex imgId imgW imgH`; style: `style(css) setStyle(css) addCss(css) clearCss() markStyle()`; dirty: `dirty() markLayout() markPaint()`.
- Events: flags (section 4); polling `while (ui.poll(&ev)) { ev.kind == UI.EV_CLICK|EV_SUBMIT ... }`; handlers `n.on(UI.EV_CLICK, fn as void*, nullptr)` (`ev.stop`). Fields `kind node key ch x y mods text`.
- Scroll: `ui.wheel(dy)` scrolls what is under the mouse; `n.scrollBy/scrollTo/scrollMax`; `overflow: auto` nodes need a set height. Geometry after `ui.frame()`: `n.box.x/y/w/h` (reading only).
- Tree: `append insertBefore remove destroy first last next prev parent findId findTag hasClass`; `n.userData`.

## 13. Files
- `D.openFile(title, filterName, "*.gb;*.gba")`, `D.saveFile`, `D.pickFolder` (return "" if cancelled).
- `Fs`: `exists isDirectory isFile stat fileSize createDir createDirAll removeFile removeDir rename copy scan(path,&List<Entry>) freeEntries listDir walk removeAll tempFile`. Contents: `IO.readBytes(path, dst, cap) => i64`, `IO.writeBytes(path, src, n) => bool`, or `CFile.fopen/fread/fwrite/fclose`.

## 14. Pre-ship checklist
1. Design-system block; every visible node has a class. 2. Page background set; no default white/grey surfaces. 3. One accent, primary action distinct, hover on every clickable. 4. Text hierarchy + nowrap/overflow on fixed boxes. 5. Fixed panels account for padding/border. 6. Empty, selected and toast states exist. 7. Layout from window size; checked at 800x600 and 1920x1080. 8. Lists pooled. 9. `pen.*` only for picture/toasts. 10. Title bar: layout uses `win.height() - TB_H`, pen y adds `TB_H`. 11. Theme: no inline colours on themed nodes; `.on` after `.chip`, `.sel` after `.gcard`. 12. Screenshot compared.
