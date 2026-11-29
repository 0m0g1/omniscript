# OmniScript Canvas + Ui guide (v1)

Sources: the `--doc-show standard/1/Canvas.os` listing you pasted, `Tree.os`, `Events.os`, `Root.os`, and the working browser code (`browser/main.os`, `chrome.os`, `inspector.os`, `browser.os`).
Nothing here is guessed. Tags:
- **[src]** read in a library source file or `--doc-show` listing
- **[use]** appears in code that has run (browser, inspector)
- **[gap]** I have not seen the definition; the file to send is named at the end (section 7)
- Code samples are untested unless marked; run them once and tell me what breaks.

Syntax rules are in `OMNISCRIPT_SYNTAX_GUIDE.md`. Colours are `0xRRGGBBAA` (u32).

---

## 1. The two layers

```
standard/1/Canvas.os   window + Pen2D (immediate-mode drawing, simple widgets) + Pen3D       <- "Canvas"
standard/1/Ui.os       retained tree of Nodes + CSS + layout + events, drawn through Pen2D     <- "Ui" (alias UI)
your app               uses Canvas only (games, emulators), or Canvas + Ui (tools, the browser)
```

- Use **Canvas alone** when you draw every pixel yourself: games, emulators, visualisers.
- Use **Ui** when you want buttons, text, inputs, layout and scrolling. Ui sits on top of a Canvas window and draws via the window's Pen2D.
- Both can mix: the inspector draws with `pen.text/fillRect` directly while Ui handles the toolbar **[use]**.

---

## 2. Canvas

### 2.1 Window and frame loop **[use]** (from `browser/main.os`)

```omniscript
module C = import "standard/1/Canvas.os";

let app: C.Canvas;
if (!app.init()) { /* no window system */ }
let win = app.createWindow("My App", 640, 360);      // C.Win*, nullptr on failure
if (win == nullptr) { app.quit(); }
let pen: C.Pen2D* = win.context2d();                  // the 2D drawing context for this window

while (app.frame()) {                                 // false once the window is closed
    let t: double = app.time();                       // seconds since start (the browser multiplies by 1000.0 for ms)
    if (win.keyPressed(256)) win.close();             // Esc
    // draw here ...
    app.present();                                    // show the frame
}
app.quit();
```

- `Canvas`: `init() => bool`, `createWindow(title, w, h) => Win*`, `createWindowEx(title, w, h, api)`, `frame() => bool`, `present()`, `time() => double`, `quit()`. **[src]**
- Render API constants: `API_AUTO = -1`, `API_GL = 0`, `API_VULKAN = 1`, `API_SOFTWARE = 2`; `createWindowEx(..., api)` picks one. **[src]**
- `win.beginFrame()` / `win.endFrame()` exist; the normal loop does not call them. They are used only to draw one extra frame outside the loop (the Windows live-resize callback in `main.os`). **[use]**

### 2.2 Win **[src]**

| Member | Purpose |
|---|---|
| `width()`, `height() => int` | window size in pixels |
| `setTitle(t: char*)`, `close()`, `isOpen` (field) | title / quit |
| `context2d() => Pen2D*`, `context3d() => Pen3D*` | drawing contexts |
| `win.win.h` | the raw GLFW handle, for `glfw*` calls from `standard/1/c/glfw.os` **[use]** |

Input (call inside the frame loop):

| Call | Meaning |
|---|---|
| `keyDown(k)` | held now |
| `keyPressed(k)` | went down this frame |
| `keyRepeat(k)` | key repeat (typing, scrolling) |
| `shiftDown()`, `ctrlDown()`, `altDown()` | modifiers |
| `typedText() => char*` | characters typed this frame |
| `backspace() => bool` | |
| `mouseDown()`, `mousePressed()`, `mouseReleased()`, `rightDown()`, `rightPressed()`, `doubleClicked()` | buttons |
| `wheelX()`, `wheelY() => float` | wheel notches this frame, + = rolled up **[use]**; not in the older listing, so **[gap]** for exact semantics |

Key codes are GLFW codes (`k`): letters are the **uppercase ASCII code** (`'A'` = 65, `GK_A`), digits are `'0'..'9'` (48..57), plus
`256` Esc, `262` Right, `264` Down, `265` Up, `266` PgUp, `267` PgDn, `294` F5, `301` F12. **[use/src]** `KEY_FIRST = 32`, `KEY_LAST = 348`.
`keyToChar(k, shift) => int` converts a key to a character. **[src]**

### 2.3 Pen2D: drawing **[src]**

Coordinates are in pixels, origin top-left, `float`s. Every colour is `u32` RGBA.

```omniscript
pen.clear(0.1, 0.1, 0.13, 1.0);                         // r,g,b,a in 0..1
pen.fillRect(x, y, w, h, 0x5B7CFAFF);                   // filled rectangle
pen.rect(x, y, w, h, thickness, 0xFFFFFFFF);            // outline
pen.fillTriangle(x1, y1, x2, y2, x3, y3, c);
pen.line(x1, y1, x2, y2, thickness, c);
pen.circle(cx, cy, r, c);                                // filled
pen.text(x, y, "hello", 0xFFFFFFFF);
pen.textScaled(x, y, "hello", c, 2.0);
let w: float = pen.textWidth("hello", 1.0);
let h: float = pen.textHeight(1.0);                      // ~16 px at scale 1.0 (the Ui assumes cellH 16, cellW 8)
pen.pushClip(x, y, cw, ch);  /* draw */  pen.popClip();  // integer clip rectangle; always pair push/pop
```

Images:
```omniscript
let id: u32 = pen.createImage(pixels_u8_ptr, w, h);     // RGBA8, 4 bytes per pixel; 0 = failed. Max 64 images (MAX_IMAGES).
pen.image(id, x, y, w, h);                               // draw scaled
pen.imageTinted(id, x, y, w, h, 0xFFFFFFFF);  pen.imageFlipped(id, x, y, w, h);
pen.freeImage(id);
// SVG: pen.createImageSvg(bytes, len, scale, color, &w, &h) => u32   [use in browser.os; not in the older listing: gap]
```
There is **no "update image"** call: to change pixels, `freeImage` then `createImage` again. For a per-frame display (emulator) drawing
rectangles is simpler (see 6.3).

Other: `width()`, `height()`, `begin(w, h)`, `flush()`, `reset()`; custom fragment shaders `createShader(fragBody)`, `shaderRect(p, x, y, w, h)`,
`freeShader(p)`; offscreen/software: `initSoftware(w, h)`, `pixels() => u8*`, `pixelWidth()`, `pixelHeight()` (used by Pen2D's own self test).

Order matters: things you draw later cover earlier ones. Ui paints in `ui.frame()`, so draw your overlay **after** `ui.frame()` and before `app.present()`. **[use: inspector]**

### 2.4 Pen2D: built-in widgets **[src]**

Immediate widgets owned by the pen: `createButton(text, x, y, w, h)`, `createCheckbox(text, x, y)`, `createSlider(x, y, w, lo, hi)`, `createLabel(text, x, y)`,
`createTextBox(x, y, w)` return `Widget*` (`.setText()`, `.getText()`, `.selectAll()`, `.show()`, `.hide()`), `destroyWidget(wd)`.
Ui's `button()`/`input()` use these internally (`Node.wd`), so prefer Ui unless you are not using it.

Default theme colours: `UI_IDLE 0x3A3A46FF`, `UI_HOT 0x4A4A5CFF`, `UI_ACTIVE 0x5B7CFAFF`, `UI_PANEL 0x2A2A33FF`, `UI_BORDER 0x55556AFF`,
`UI_TEXT 0xE8E8F0FF`, `UI_DIM 0x6A6A7AFF`, `UI_SEL 0x3A5BC8FF`, `UI_FOCUS 0x8FA8FFFF`. **[src]**

### 2.5 Pen3D **[src]**
`init`, `size(w, h)`, `clear(r,g,b,a)`, `camera(ex,ey,ez, tx,ty,tz, fovDeg)`, `light(x,y,z)`, `createCube(&mesh)`, `createMesh(...)`, `draw(mesh, model, color)`,
`drawTextured(mesh, model, color, tex)`. Matrix helpers: `matIdentity, matMul, matTranslate, matScale, matRotateX/Y, matPerspective, matLookAt`. Not used by the browser.

---

## 3. Ui

### 3.1 Setup and frame loop **[use]**

```omniscript
module C  = import "standard/1/Canvas.os";
module UI = import "standard/1/Ui.os";           // the alias MUST be UI

let app: C.Canvas;  app.init();
let win = app.createWindow("App", 800, 500);
let ui: UI.Ui;
ui.init(win);                                    // GUI backend; ui.initTui(80, 24) = text-terminal backend [src]
let root: UI.Node* = ui.root();                  // an <html> node that fills the window (ui.fillWindow = true)

while (app.frame()) {
    ui.frame();                                  // events -> cascade -> layout -> paint -> backend (all in one call)
    /* read flags / poll events here */
    app.present();
}
ui.destroy();
app.quit();
```

`ui.frame()` order: widget results -> node flags and events -> mouse/keys -> cascade (if dirty) -> layout (if dirty) -> widget rectangles -> display list (if dirty) -> backend. **[src]**
Set `ui.fillWindow = false` for documents that grow and scroll (the browser's page). **[src]**

### 3.2 Building the tree **[use]**

```omniscript
let bar: UI.Node* = root.row();                  // horizontal container
bar.gap = 8.0;  bar.padding = 8.0;               // sugar fields; call bar.dirty() if you set them AFTER the first frame
let ok  = bar.button("OK");
let who = bar.input();       who.grow = 1.0;     // text field, fills the free space
let msg = root.label("");
let pg  = root.progress(0.0);                    // later: pg.setRange(0.0, 1.0, value)
let box = root.box();        box.style("overflow: auto;");   // generic block
```

- Seen working: `row()`, `box()`, `label(text)`, `button(text)`, `input()`, `progress(v)`, `select()` **[use]**. Also documented in `Root.os`: `panel()`. The complete list lives in `Ui/Api.os` **[gap]**.
- From HTML: `UI.createByTag("div")`, `UI.createText("hi")`, `node.newChild("span")`, `node.addText("hi")`. **[src]**
- **Nodes are heap objects.** Never declare `let n: UI.Node;` on the stack; always create with the functions above (they `malloc` + `memset` and run `initTag`).
- Structure: `append(c)`, `insertBefore(c, ref)`, `remove()` (detach), `destroy()` (free subtree), `detach()`. Walk with `first/last/next/prev/parent` or the element-only `firstEl()/nextEl()/prevEl()`. **[src]**
- Find: `findId(id)`, `findTag(tag)`, `contains(n)`, `hasClass(c)`. **[src]**

### 3.3 Content, attributes, state **[src]**

| Call | Effect |
|---|---|
| `setText(s)` / `text` | label/button caption, text-run content |
| `setValue(s)` / `getValue()` | text input value |
| `setChecked(b)`, `checked` | checkbox/radio |
| `setRange(lo, hi, v)` | slider/progress |
| `setDisabled(b)`, `disabled` | |
| `setAttr(name, v)`, `getAttr(name)` (nullptr if absent), `hasAttr`, `removeAttr` | HTML attributes (`hidden` hides a node) |
| `setInputType("password")` | input kinds |
| `selIndex` | chosen `<option>` index of a `<select>` |
| `imgId`, `imgW`, `imgH` | an `<img>`'s Pen2D image id and natural size; set them and call `markStyle()` |

Dirty flags: setters mark the node and its ancestors; `markStyle()`, `markLayout()`, `markPaint()`, `dirty()`. **[src]**

### 3.4 Styling **[src/use]**

```omniscript
root.style("display: flex; flex-direction: column;");       // inline CSS (returns the node)
bar.setStyle("padding: 6px; gap: 6px; background-color: #2a2a33;");
ui.addCss("button:hover { background-color: #444; }");        // global stylesheet rules
ui.clearCss();
ui.setTheme(fgColor, bgColor);
```

- **Stylesheets are global**: a rule like `button { ... }` also restyles your own toolbar. Inline `style()` wins for the properties it sets.
- Sugar fields read after the cascade: `gap, padding, grow, width, height` (`UNSET` = not used), plus `tabIndex`.
- Layout: block, inline, flex (row/column, `gap`, `flex-grow`), tables, absolute positioning, `overflow: auto/scroll`, z-index. **[src: layout code references DP_/PS_]**
- **Which CSS properties are supported** is not listed anywhere I can read. The inspector's Styles tab marks each declaration `applied`, `UNSUPPORTED`, `invalid` or `overridden`; turn it on with `ui.recordStyles = true` then `root.markStyle()`. **[use]**

### 3.5 Events: three ways

1. **Flags** (simplest). After `ui.frame()` these are true for exactly one frame: `node.clicked` (also on ancestors), `pressed` (buttons), `changed`, `submitted` (Enter in an input). `focus`, `hover`, `active`, `checked` are held states. **[use: chrome.os]**
   ```omniscript
   ui.frame();
   if (ok.pressed) { /* clicked */ }
   if (who.submitted) { go(who.getValue()); }
   ```
2. **Polling** a queue of `Event`s. **[use: main.os]**
   ```omniscript
   let ev: UI.Event;
   while (ui.poll(&ev)) {
       if (ev.kind == UI.EV_CLICK) { /* ev.node is the deepest element hit */ }
       if (ev.kind == UI.EV_SUBMIT) { }
   }
   ```
3. **Handlers** per node (run inside `ui.frame()`, bubbling). **[src]**
   ```omniscript
   function onClick(n: UI.Node*, ev: UI.Event*, user: void*) => void { ev.stop = true; }
   ok.on(UI.EV_CLICK, onClick as void*, nullptr);
   ```
   Kinds: `EV_CLICK, EV_HOVER, EV_KEY, EV_INPUT, EV_CHANGE, EV_FOCUS, EV_BLUR` (and `EV_SUBMIT` via polling). `ev.stop` ends bubbling, `ev.cancelled` is preventDefault.

`Event` fields: `kind, node, key, ch, x, y, mods (1 shift, 2 ctrl, 4 alt), text, cur, stop, cancelled, dispatched`. **[src]**
Focus/hover: `ui.focused()`, `ui.hovered()`. `ui.dispatch()` may be called directly; handlers run once. **[src]**
Host data: `node.userData` + optional `node.destroyFn` (called before the node is freed). **[src]**

### 3.6 Scrolling **[use]**
```omniscript
let wy: float = win.wheelY();
if (wy != 0.0) { let moved: bool = ui.wheel(0.0 - wy * 60.0);   // scrolls whatever is under the mouse; false if nothing could
                 if (!moved) page.scrollBy(0.0 - wy * 60.0); }    // else scroll a node yourself
page.scrollTo(0.0, 0.0);   page.scrollMax();   page.scrollByX(dx);
```
`overflow: auto` nodes scroll; their height must be set (`page.height = h; page.dirty();`), as `Chrome.fit()` does every frame.

### 3.7 Geometry **[use]**
After `ui.frame()`, `node.box.x/y/w/h` is the border box in document coordinates (`uiapi.os: boxX/boxY/boxW/boxH`).

---

## 4. Patterns that already work (copy these)

- **Browser shell** (`browser/main.os`): window, `ui.init`, chrome, loop `chrome.fit(win); ui.frame(); poll events; chrome.update(); app.present();`.
- **Resize on Windows**: dragging a window edge blocks `glfwPollEvents`, so register `glfwSetWindowRefreshCallback` and `glfwSetFramebufferSizeCallback` and draw a full frame inside them (`win.beginFrame(); ui.frame(); win.endFrame()`), guarded by a busy flag. **[use]**
- **Live inspector**: draw with `pen.*` after `ui.frame()` so it overlays the page. **[use]**
- **Async work**: only the main thread may call Ui or Pen2D; workers hand results over (the image loader). **[use]**

## 5. Gotchas
1. `module UI = import "standard/1/Ui.os";` The alias must be `UI`.
2. Flags like `pressed` are valid for one frame only; read them right after `ui.frame()`.
3. Sugar fields (`gap, padding, grow, width, height`) set after creation need `node.dirty()`.
4. Page CSS is global; scope it yourself if the page can restyle your chrome.
5. `<select>` popups are pending on the Ui side (the paint hook), so dropdowns currently do not open.
6. Pen2D allows 64 images and 256 widgets (`MAX_IMAGES`, `MAX_WIDGETS`); free images you stop using.
7. Never keep a Node* after `destroy()`; remove it from the tree first.

---

## 6. Examples (untested: run and report)

### 6.1 Hello Canvas
```omniscript
module C = import "standard/1/Canvas.os";
let app: C.Canvas;
app.init();
let win = app.createWindow("Hello", 640, 360);
let pen: C.Pen2D* = win.context2d();
while (app.frame()) {
    if (win.keyPressed(256)) win.close();
    pen.clear(0.1, 0.1, 0.13, 1.0);
    pen.fillRect(20.0, 20.0, 120.0, 60.0, 0x5B7CFAFF);
    pen.text(30.0, 40.0, "Hello Canvas", 0xFFFFFFFF);
    app.present();
}
app.quit();
```

### 6.2 Counter with Ui
```omniscript
module C  = import "standard/1/Canvas.os";
module UI = import "standard/1/Ui.os";
let app: C.Canvas;
app.init();
let win = app.createWindow("Counter", 400, 160);
let ui: UI.Ui;
ui.init(win);
let root: UI.Node* = ui.root();
let bar: UI.Node* = root.row();
bar.gap = 8.0;  bar.padding = 12.0;
let btn: UI.Node* = bar.button("Click me");
let lbl: UI.Node* = bar.label("0");
let count: int = 0;
while (app.frame()) {
    ui.frame();
    if (btn.pressed) { count++; lbl.setText(`${count}`); }
    app.present();
}
ui.destroy();
app.quit();
```

### 6.3 Emulator display: 64x32 framebuffer scaled x10
```omniscript
// fb: [2048]u8 of 0/1.  Draw each lit pixel as a rectangle: 2048 fillRects/frame is cheap.
let SCALE: float = 10.0;
pen.fillRect(0.0, 0.0, 64.0 * SCALE, 32.0 * SCALE, 0x000000FF);
for (let y: int = 0; y < 32; y++) {
    for (let x: int = 0; x < 64; x++) {
        if (fb[y * 64 + x] != 0) pen.fillRect(x as float * SCALE, y as float * SCALE, SCALE, SCALE, 0xFFFFFFFF);
    }
}
```
Keypad: Chip-8 keys `1 2 3 C / 4 5 6 D / 7 8 9 E / A 0 B F` map to the keyboard block `1 2 3 4 / Q W E R / A S D F / Z X C V`. Test each with `win.keyDown('Q' as int)` (letters are uppercase ASCII codes; **[gap]** whether a char literal works as `keyDown` argument, so use numeric `81` if not).
Timing: use `app.time()` (seconds) with an accumulator so the CPU runs ~10 steps per frame and the 60 Hz timers do not depend on the frame rate.

---

## 6a. Files and folders: three ways to let the user choose

| Way | Where | Platform | Needs |
|---|---|---|---|
| Native dialogs | `standard/1/Dialogs.os` | Windows | system DLLs (`comdlg32`, `shell32`, `ole32`) |
| Drag and drop | GLFW drop callback | every OS GLFW supports | `glfwSetDropCallback` in `c/glfw.os` |
| Ui file picker | `standard/1/FilePicker.os` (app-level module, not part of Ui.os) | any OS | `Fs.scan` (confirmed) |

### Native Windows dialogs **[src: written, untested]**
```omniscript
module D = import "standard/1/Dialogs.os";
let f: char* = D.openFile("Open ROM", "Chip-8 ROMs", "*.ch8;*.rom");   // "" if cancelled
let s: char* = D.saveFile("Save as", "Text", "*.txt");
let d: char* = D.pickFolder("Choose a folder");
```
- Modal: the call returns when the dialog closes, so your frame loop pauses (call it from a click handler, not inside a draw step).
- `OFN_NOCHANGEDIR` is set, so relative paths in your app keep working after the dialog.
- Struct layouts are written by byte offset for 64-bit Windows (OPENFILENAMEA = 152 bytes, BROWSEINFOA = 64 bytes), so nothing depends on how OmniScript lays out structs.
- Returned strings are malloc'd and never freed (a few hundred bytes per call).
- Test file: `docs/examples/p32_dialogs.os` opens all three.
- Guesses to confirm with the first run: bare system DLL names in `extern`, `&buf[off] as u32*` and writing through `q[0]`.

### Drag and drop **[pattern: same as the resize callbacks in main.os]**
```omniscript
// add to the extern block in standard/1/c/glfw.os:   fn glfwSetDropCallback(w: void*, cb: void*) => void*;
let g_dropped: char* = "";
function onDrop(w: void*, count: int, paths: char**) => void {
    if (count > 0) g_dropped = U.dup(paths[0]);        // GLFW frees `paths` when the callback returns, so copy
}
G.glfwSetDropCallback(win.win.h, onDrop as void*);
// frame loop:   if (g_dropped != "") { open(g_dropped); g_dropped = ""; }
```

### Ui file picker: `standard/1/FilePicker.os` **[written, untested]**
It lives beside `Dialogs.os`, not inside `Ui.os`: Ui only talks to Canvas (see the `Ui.os` header), and the picker needs `Fs` and `List`.
A full-window overlay made of Ui nodes: title, Up button, path box, scrolling folder list, file-name box, Open/Cancel.
```omniscript
module FP = import "standard/1/FilePicker.os";
let fp: FP.FilePicker;
fp.init(ui.root());                                   // once, after ui.init

// open it from a button; folderMode = true picks a folder; the last argument filters files by extension ("" = all)
if (openBtn.pressed && !fp.active) fp.open("C:/dev", false, ".ch8");

// every frame AFTER ui.frame():
fp.update();
fp.fit(win.width(), win.height());
if (fp.done) { fp.done = false;  if (fp.result != "") { load(fp.result); } }     // result "" = cancelled
```
- Folders are listed first as `[name]`; click one to enter it, click a file to select it, **Open** (or typing a full path and pressing Enter) confirms.
- Typing a path in the box and pressing Enter jumps anywhere, which is also how you change drive (`D:/`).
- Paths use `/`; Windows accepts it. Up never goes above a drive root.
- Listing a folder uses `Fs.scan(path, &entries)` which fills `L.List<Fs.Entry>`; `Entry` has `name: Str.String`, `isDir`, `isLink`. Folders with more than 400 entries are cut (`MAX_ROWS`).
- Guesses: `position: absolute; z-index` and `display: flex` column layout are honoured by your cascade; a button per row is acceptable for lists of a few hundred entries. If the overlay does not cover the window, tell me what you see and I'll change the styles.
- Demo: `filepicker_demo.os`.

### The Fs API the picker uses **[src: your doc-show]**
`exists, isDirectory, isFile, stat(path, &Stat), fileSize, createDir, createDirAll, removeFile, removeDir, rename, copy(src, dst, overwrite)`,
`scan(path, &List<Entry>)`, `freeEntries(&list)`, `listDir(path, &List<String>)`, `walk(path, &List<String>)`, `removeAll`, `tempFile(&String)`.
`Stat` = `size: u64, modified: i64, isDir, isFile`. Reading file *contents* is not in `Fs`; use `Fs.fileSize` plus the C file calls below.

### Reading and writing file contents **[use: browser/net/loader.os]**
`standard/1/c/file.os` is a binding to the C library; `--doc-show` only lists its constants (`SEEK_SET 0`, `SEEK_CUR 1`, `SEEK_END 2`, `EOF -1`) because it does not print `extern` functions. These calls are confirmed by working code (local page loading, the CSV download):
```omniscript
module CFile = import "standard/1/c/file.os";
let f: void* = CFile.fopen(path, "rb");            // nullptr if it cannot open; "wb" to write
CFile.fread(buf as void*, 1, size, f);             // (buffer, element size, count, file)
CFile.fwrite(data as void*, 1, n, f);
CFile.fclose(f);
```
`fileio.os` wraps this: `IO.readBytes(path, dst, cap) => i64` (bytes read, -1 on failure) and `IO.writeBytes(path, src, n) => bool`. For a Chip-8 ROM: `IO.readBytes(path, &ram[0x200], 3584)`, where `ram` is a `[4096]u8`.
Not confirmed: `fseek`/`ftell`/`fgets`/`fputs` exist (the `SEEK_*` constants suggest `fseek` does), and what `fread` returns (the browser ignores it).

### Time **[src: your doc-show]**
`monotonicMs() => u64`, `monotonicNs() => u64`, `unixSeconds()`, `unixMs()`, `sleep(ms: u64)`, and `Stopwatch` (`start()`, `elapsedMs()`, `elapsedSeconds()`, `restart()`).
For an emulator frame loop, use `monotonicMs()` or a `Stopwatch` with an accumulator, in addition to `app.time()`.

---

## 7. What I still need to fill the [gap]s
Run these and paste the output (each is a `--doc-show`, or just attach the files):
1. `standard\1\Ui\Api.os` (the whole sugar API: `panel, row, col, grid, checkbox, slider, select, image ...`)
2. `standard\1\Ui\Types.os` and `Constants.os` (`EV_*`, `NK_*`, `CK_*`, `DP_*`, tag table)
3. `standard\1\Ui\Css.os` (the supported property list), `Control.os`, `Popup.os`
4. `standard\1\Canvas.os` again with `--doc-show` (the version I have is older: `wheelX/Y`, `createImageSvg`, `isOpen` are missing)
5. `standard\1\c\glfw.os` (does it already declare `glfwSetDropCallback`?) (file reading is covered now: see 6a)
