# OmniScript Canvas + Ui guide (v3): how to build apps that do NOT look like default UI

Read Part A BEFORE writing any Ui code. Part B (below) is the v1 reference with corrections.
Companion: `OMNISCRIPT_SYNTAX_GUIDE.md`. Tags: **[verified]** seen working in a screenshot or run (Omni Handheld, `gameboy.os` v13..v21); **[src]** read in a library source file; **[unverified]** present in source but not seen working. Colours are `0xRRGGBBAA` in code and `#rrggbb` in CSS.

New in v3: **[tested]** = seen passing on the test page (`ui_test.os`) or confirmed by the author (2026-11-29, GUI backend). **[unverified]** = written but no run reported. Where Part B disagrees with Part A, Part A wins.

## 0. Current status

| Feature | Status |
|---|---|
| Long title shrinks in a flex row; nested rows with `space-between` | **[tested]** |
| Button captions centred (explicit, natural and stretched height) | **[tested]** |
| `box-sizing: content-box` / `border-box` (200px width + 20px padding + 2px border = 244 / 200) | **[tested]** |
| Image `opacity` | **[tested]** |
| Open `<select>` list over a text input | **[tested]** |
| Paste from another program into a Pen2D input | **[tested]** |
| Pen2D input keeps text through hide / show | **[tested]** |
| Copy from an input to another program; text kept through input type switches | **[unverified]** |
| Hover on a selected chip (`.on:hover`) | **[unverified]** (selection itself shows correctly) |
| Native text input (section 12) | **[unverified]** |
| Custom title bar (section 13) | **[unverified]** |
| Terminal (TUI) backend (section 14), render-only, no input | **[unverified]** |

---

# Part A: design rules

## 1. Why AI-written apps look "default" (and how to avoid it)

1. **Stock widgets.** `input()`, `select()`, checkbox, radio and range are Pen2D widgets drawn over the page with their own look; CSS reaches them only partly (see section 6). Before the v2 Ui patch `button()` was one too, so every toolbar looked like a 1998 dialog.
2. **No stylesheet.** Building `root.row()` + `button()` + `label()` and stopping. Without `ui.addCss(...)` and classes nothing has a background, radius, padding or hierarchy.
3. **One size, one colour.** Everything the same font size, same grey, same spacing. Real UIs have a title level, a body level and a dim level, plus one accent colour.
4. **Full-width rows.** A list of full-width flat rows with a tiny thumbnail is the "default library" look. Use cards, a grid, or at least fixed-width content.
5. **Text that wraps or overflows** inside fixed boxes (half-cut second lines). Always set `white-space: nowrap; overflow: hidden` on titles in cards and toolbars.

Rule of thumb: **if you did not write CSS for an element, it will look default. Every visible element gets a class.**

## 2. The workflow (follow in this order)

1. Pick a **design system** (section 8): palette, 3 font sizes, 2 radii, spacing unit. Write it as one `addCss` block at the top of `main`.
2. Set the page background: `root.style("background-color: #111118;")`.
3. Build the tree with helper functions (`mkBtn`, `spacer`, section 9) so every control gets its class at creation.
4. Toggle state with `setAttr("class", ...)`, `setAttr("hidden","hidden")`, `setText`, never by rebuilding nodes each frame.
5. Draw with `pen.*` ONLY for things Ui cannot do (an emulator picture, a game canvas, a toast). Never overlay pen drawings on top of Ui content by guessing coordinates.
6. Run, take a screenshot, compare against the checklist in section 11.

## 3. CSS that works **[src: Css/Properties/Property.os `cssSupportedProps`]**

Recognised property names (anything else returns UNSUPPORTED, silently):

```
font-size display position color background-color background font-weight font-style text-align text-decoration
text-decoration-line line-height text-wrap white-space width height min-width max-width min-height max-height
margin (+ -top/-right/-bottom/-left/-inline/-block...) padding (+ sides, -inline, -block) box-shadow text-shadow
border border-top/right/bottom/left border-width border-color border-style border-radius box-sizing
overflow overflow-x overflow-y opacity visibility z-index top right bottom left inset
flex-direction flex-wrap flex-flow flex-grow flex-shrink flex-basis flex gap row-gap column-gap
grid-gap grid-template-columns grid-column grid-auto-rows grid-auto-flow
align-items align-self justify-content place-items place-self cursor user-select list-style
transition transition-property transition-duration transition-timing-function transition-delay will-change
outline background-image background-size background-position background-repeat aspect-ratio
transform fill filter mix-blend-mode backdrop-filter font-family color-scheme scroll-behavior
```

Behaviour I have actually seen or read:

| Feature | Status |
|---|---|
| Class selectors `.a`, combined `class="a b"`, `:hover` on classes | **[verified]** |
| `background-color`, `color`, `border` (1-2px solid colour), `border-radius` (cards, labels, chips, buttons) | **[verified]** |
| `font-size`, `font-weight: bold`, `padding`, `margin-bottom`, `align-items`, `gap` | **[verified]** |
| `width`/`height`/`min-width`, `overflow: hidden`, `white-space: nowrap`, `line-height`, `text-align: center`, `display: block` | **[verified]** |
| `box-shadow` with blur, `linear-gradient` backgrounds | **[verified in Paint source; gradient on bars/panels worked in run]**. Shadow blur is approximated by stacked copies. |
| `linear-gradient`: vertical (`180deg`) or horizontal (`90deg`) only; diagonals snap to the nearest axis; **ignores border-radius** | **[src]** so use it on square bars and panels, not on rounded cards. |
| Per-corner `border-radius` (`8px 8px 0 0`) | **[src]** |
| `opacity`, `z-index`, `position: absolute`, `overflow: auto` + scroll | **[src]** |
| `flex-wrap`, `grid-*`, `aspect-ratio`, `transition`, `transform`, `filter`, `backdrop-filter` | **[unverified]**: accepted by the parser; check with `ui.recordStyles`. Do not build a layout on them without a test run. |
| `font-family`, `font-style: italic` | accepted but **no effect**: one bitmap font (8x16 scaled), italic ignored, bold = drawn twice 1px apart **[src: Gui.os]** |
| Gradients with `url()`, images as `background-image` | url images need the host loader (`n.bgImgId`); not used by apps so far |

**Box sizing:** `width`/`height` do NOT include padding and border by default (a 56x50 button with 8px padding became 74px tall and overflowed a fixed panel) **[verified]**. Either subtract padding yourself, give pad-like buttons `padding: 0px`, or try `ui.addCss("* { box-sizing: border-box; }")` first thing and check **[unverified]**.

**Cascade:** `:hover` adds specificity, so `.chip:hover` beats `.on` in any order; add `.on:hover` **[src: Selectors.os]**. Rules with equal specificity apply in definition order, later wins **[verified]**: define `.chip` before `.on`, `.pgb` before `.sel`. Inline `setStyle()` wins over class rules for the properties it sets.

**Global CSS:** a rule like `button { }` restyles every button including your toolbar. Prefer classes.

## 4. Text and typography

- One font: 8x16 bitmap scaled by `font-size / 16`. Sizes that are multiples of 16 (16, 24, 32) are crispest; other sizes are scaled and a little soft **[src, inference]**. Typical scale: body 14-16px, title 18-20px bold, hero 28px bold, dim text 13-14px.
- Hierarchy comes from size, weight and colour, not from the font: title `#ffffff` bold, body `#e8e8f0`, dim `#9a9ab0`, accent `#8FA8FF`.
- Titles in cards/toolbars: `white-space: nowrap; overflow: hidden;`. In a flex row either non-visible `overflow` or an explicit `min-width` lets the item shrink below its content **[src: Flex.os flexFloor]**; the combination with `min-width: 0px` is **[tested]**. There is no `text-overflow: ellipsis` yet.
- Rows default to `align-items: stretch`: one wrapped child makes every sibling taller. Use `align-items: center` on toolbars.
- Interpolated strings work for text and `char*`: ``label.setText(`${n} / ${m} games`)`` **[verified]**.

## 5. Layout recipes

- App shell: `root` -> `screen` boxes (one per screen; hide the others with `setAttr("hidden","hidden")`) **[verified]**. Header = `row()` with a class, content below.
- Spacer in a row: `let sp = row.box(); sp.grow = 1.0;` pushes the following items to the right **[verified]**.
- Sugar fields (`gap`, `padding`, `grow`, `width`, `height`) are fine at creation; call `n.dirty()` if you change them after the first frame.
- Fixed-size card in a row: `r.setStyle("width: 190px; height: 222px; padding: 10px;")`. Row gap via `row.gap = 12.0`.
- Centering a column: `[spacer grow] [column width: 440px] [spacer grow]` in a row **[verified]**.
- Grid: build **explicit rows** of fixed-width cards (pool of R rows x C cards), compute columns from `win.width()`, hide the unused cards/rows. This works **[verified]**; `flex-wrap` is unverified.
- Window size: read `win.width()` / `win.height()` each frame and derive counts; do not assume 800x600.
- Do NOT position by reading node geometry (`node.box`) or aligning `pen` overlays to it; use real nodes **[learned]**.

## 6. Controls: what CSS can and cannot do

| Control | Drawn by | CSS |
|---|---|---|
| `label`, `box`, `row`, `img` | Ui Paint | everything in section 3 |
| `button` (with the v2 Ui patch, section 10) | Ui Paint (a styled box) | everything in section 3 **[verified]** |
| `button` (old Ui) | Pen2D widget | colours only; square, no padding. Use a **label button** instead (`.clicked`, section 9) |
| `input` text box (default) | Pen2D widget | the widget draws with fixed theme colours; CSS colours, radius, padding and font size are not passed to it **[src: Control.os, WidgetUpdate.os]**. Ui no longer paints the CSS box under it **[unverified on its own]**. For a styled input see section 12. |
| `select`, checkbox, radio, range | Pen2D widget | as input. Select popup: see gotcha 5. |
| `progress`, `meter` | Ui Paint (no widget) | fixed look (grey track, accent fill) |

Pen2D widgets draw above the page and are not clipped by scroll areas: a partly visible one is drawn whole **[tested: reproduced]**. The `<select>` popup hides widgets under it; do not put a Pen2D input under your own overlays.

A box button centres its caption vertically; `display: flex` / `grid` buttons follow their own alignment properties **[src: Block.os centerButton]**.

## 7. Interaction

- Read flags right after `ui.frame()` (one-frame): `clicked` (also true on every ancestor, so test child buttons BEFORE the row), `changed`, `submitted` (Enter in an input), and for real buttons `pressed`.
- Held states: `hover`, `active`, `focus`. For a hold-to-press control (game pad) use `n.active || (n.hover && win.mouseDown())` **[verified]**.
- CSS reacts to state: `.btn:hover`, `.btn:active`, `.card:hover` **[hover verified]**. Use a selected state as a class (`"card sel"`), not as inline style.
- Keyboard: Enter/Space activate the focused button (v2 patch). App keys via `win.keyPressed(code)`; ignore them while an input has focus (`input.focus`).
- Lists: pool a fixed number of rows/cards (images max 64, widgets 256), rebind when the data, selection, window size or scroll changes (`rebind` flag), scroll by your own `top` index with `win.wheelY()` **[verified]**.
- Native dialogs: `D.openFile`, `D.pickFolder` from `standard/1/Dialogs.os` block the frame loop; call them from a click handler **[verified: Add game / Scan folder]**.

## 8. Design system to copy (Omni dark theme **[verified]**)

Tokens: page `#111118`, bar `#181824`, bar-2 `#14141e`, card `#1b1b27`, card-hover `#26263a`, selected `#22223a`, border `#2a2a3d`, border-control `#3d3d57`, text `#e8e8f0`, bright `#ffffff`, dim `#9a9ab0`, accent `#5B7CFA` (light `#8FA8FF`), danger `#d9689f`. Platform colours: GB `#7A9A3A`, GBC `#8E5BD8`, GBA `#2F7BD9`. Radii: cards 14px, controls 8-10px, pills 16px. Spacing unit 6-8px; bar padding 8, card padding 10, gap 12.

```omniscript
ui.addCss(".btn { background-color: #2a2a3d; color: #e8e8f0; border-radius: 10px; border: 1px solid #3d3d57; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }");
ui.addCss(".btn:hover { background-color: #3a3a58; border-color: #5B7CFA; }");
ui.addCss(".primary { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
ui.addCss(".primary:hover { background-color: #6f8cff; }");
ui.addCss(".chip { background-color: #1f1f2e; color: #b8b8cc; border-radius: 16px; border: 1px solid #34344c; padding: 6px 16px; text-align: center; cursor: pointer; }");
ui.addCss(".chip:hover { background-color: #2c2c42; }");
ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; border-color: #5B7CFA; }");     // AFTER .chip / .mini
ui.addCss(".on:hover { background-color: #5B7CFA; }");                               // .chip:hover outranks .on
ui.addCss(".bar { background-color: #181824; background-image: linear-gradient(180deg, #23233a, #151522); }");
ui.addCss(".gcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 14px; box-shadow: 0px 4px 12px rgba(0,0,0,0.45); cursor: pointer; }");
ui.addCss(".gcard:hover { background-color: #26263a; }");
ui.addCss(".sel { border-color: #8FA8FF; background-color: #22223a; }");                    // AFTER the platform border classes
ui.addCss(".sel:hover { background-color: #22223a; }");                              // .gcard:hover outranks .sel
```

Layout of a good screen: header bar (title in accent, search, spacer grow, primary action), a second bar with filter pills and a sort/count on the right, then a grid of cards, then toasts drawn with the pen. Always include an empty state ("No games yet. Use Add game...") and a selected state.

## 9. Helpers (copy these)

```omniscript
// A styled button. With the v2 Ui patch a <button> is a box, so the class reaches it fully.
// On an old Ui this still works (square widget) but the look is not customisable; then use par.label(t) here instead and read .clicked.
function mkBtn(par: UI.Node*, t: char*) => UI.Node* {
    let b: UI.Node* = par.button(t);
    b.setAttr("class", "btn");
    return b;
}
function spacer(par: UI.Node*, w: float, h: float) => void {
    let n: UI.Node* = par.box();
    n.width = w;
    n.height = h;
}
// round/square control with an exact size and centred caption (pad buttons): no padding, caption centred by line-height
function padBtn(par: UI.Node*, t: char*, w: float, h: float, cls: char*) => UI.Node* {
    let b: UI.Node* = mkBtn(par, t);
    b.width = w;  b.height = h;
    b.setAttr("class", cls);
    let hi: int = h as int;
    b.setStyle(`padding: 0px; line-height: ${hi}px; text-align: center;`);
    return b;
}
```

Class changes REPLACE the whole class string: `n.setAttr("class", "gcard pgba sel")`. `n.removeAttr("class")` clears it.

Images in cards: `let th = card.box(); th.setStyle("width:190px;height:140px;overflow:hidden;border-radius:10px;"); let im = th.newChild("img"); im.imgId = id; im.imgW = w; im.imgH = h; im.setStyle("width:154px;height:140px;margin-left:18px;"); im.markStyle();` **[verified]**. Show a placeholder label when there is no image.

## 10. Ui library changes in v2 (apply to `standard/1/Ui/`)

`button` became a styled box so CSS reaches it. Four small edits (patched copies shipped as `Ui/Tags.os`, `Events.os`, `Tree.os`, `Api.os`):

- `Tags.os`: `button` = `NK_BOX`, `DP_INLINE_BLOCK`, default `bg 0x3A3A46FF`, `color 0xE8E8F0FF`, `padPx 8`, centred. No widget is created.
- `Api.os`: `button(text)` adds the caption as a **text child** (`n.addText(s)`), not `n.text`.
- `Tree.os`: `setText` keeps the direct-text path only for `NK_CONTROL` buttons/selects; a box button updates its text child.
- `Events.os`: a click sets `pressed` on a box button (`clickElement`), and box buttons are focusable (`isFocusable`) so Enter/Space work.

`<input type=button|submit|reset>` and `<select>` stay widgets. Next native-control steps (not done): text input (caret, selection, typing in Paint/Events), checkbox/radio/range painted by Ui, select painted by Ui.
Where CSS features live: parsing/cascade in `Css/`, per-property code in `Css/Properties/*.os`, drawing in `Paint.os`, replay in `Backend/Gui.os` (needs a Pen2D primitive: `fillRoundRect`, `strokeRoundRect`, `fillGradient`, `fillRoundRect4`). Canvas/Pen2D never parses CSS.

## 11. Pre-ship checklist (an AI must tick every item)

1. A design system block exists and every visible node has a class or an explicit style.
2. No bare `button()`/`input()` look is relied on for polish; buttons come from `mkBtn`.
3. Page background set; no pure-white or pure-grey default surfaces.
4. One accent colour; primary action visually distinct; hover state on every clickable thing.
5. Text hierarchy: title / body / dim, with `nowrap` + `overflow: hidden` where text is in a fixed box.
6. Fixed-size panels account for padding and border (or use `box-sizing`/`padding: 0px`).
7. Empty state, selected state and a toast/feedback path exist.
8. Layout is computed from `win.width()/height()`; works at 800x600 and at 1920x1080 (check clipping).
9. Lists are pooled (images <= 64) and only rebuilt on change.
10. `pen.*` is used only for the emulator picture/toasts; nothing is aligned to Ui nodes by guessed coordinates.
11. Anti-patterns avoided: full-width flat rows, identical grey buttons, unstyled inputs stretched edge to edge, wrapped toolbar text.
12. Took a screenshot and compared; unverified CSS features (`flex-wrap`, `transform`, `filter`) were not used without a test.
13. After a library change, ran `ui_test.os` at a wide and a narrow width.

## 12. Native text input **[unverified]**

An input drawn and edited by Ui, so CSS, clipping and stacking apply. Off by default.

```omniscript
UI.uiSetNativeInput(true);
ui.addCss("input { background-color: #11111a; color: #e8e8f0; border: 1px solid #5a5a78; border-radius: 8px; padding: 4px 10px; }");
ui.addCss("input:focus { border-color: #8FA8FF; }");
search.setAttr("placeholder", "Search games...");
```

- Has: placeholder, password mask, focus, typing, Backspace/Delete, Left/Right, Home/End, Enter (`submitted`, `EV_SUBMIT`), `changed` / `EV_INPUT`, horizontal scroll that follows the caret.
- Missing: mouse caret placement (the caret goes to the end on focus), selection, clipboard, Tab order, caret blink. Limit 1023 chars. `textarea` stays a Pen2D widget. Mixing with Pen2D widgets may move focus oddly.
- Read with `getValue()`, set with `setValue(s)`.

## 13. Custom title bar: `standard/1/TitleBar.os` **[unverified]**

```omniscript
module TB = import "standard/1/TitleBar.os";
let bar: TB.TitleBar;
bar.init(&ui, win, root, "My App");             // before other children of root; removes the OS frame
let b: UI.Node* = bar.content.button("Menu");   // your own nodes
// loop:  ui.frame();  bar.update();
```

- CSS classes: `.tb`, `.tb-title`, `.tb-btn`, `.tb-close`. Add overrides after `init`.
- Controls do not start a drag; add `data-nodrag` to other clickable nodes. Double-click toggles maximize. Edges resize (6px zone, minimum 400x300). Subtract the 36px bar from computed heights.
- Do not rely on OS snapping, snap menu, system menu or frame shadow.

## 14. Terminal (TUI) backend

**Render-only today. No keyboard or mouse input reaches Ui.** `initTui` does not initialise Events and `frame()` skips the whole event phase **[src: Root.os]**. Nothing here has a reported test run **[unverified]**. Run `tui_test.os`.

The same tree, CSS and layout are used; the display list is drawn into a character grid and returned as one ANSI string.

```omniscript
module UI = import "standard/1/Ui.os";
module Console = import "standard/1/Console.os";

let ui: UI.Ui;
ui.initTui(80, 24);                 // columns, rows
let root: UI.Node* = ui.root();
root.label("Hello terminal");
ui.frame();                         // cascade -> layout -> paint -> character grid
Console.log(ui.tuiText());          // ANSI, 24-bit colour; ui.tui.plainText() = same grid without escapes
ui.destroy();
```

- **Your loop:** the backend never prints, reads input or sleeps. To update, change nodes, call `ui.frame()`, print again. `tuiText()` starts with cursor-home but does not clear the screen. The string is valid until the next `tuiText()` / `plainText()` call. Whether `Console.log` adds a newline that scrolls a full-height frame is not checked.
- **Do not rely on** `clicked`, `pressed`, `changed`, `submitted`, `hover`, `focus`, `poll()`, handlers, or mouse scrolling. Change state in code (`setText`, `setValue`, `setAttr`, `scrollBy`).
- **Size is fixed** at `initTui`; there is no resize call or terminal size detection.
- **Units [src]:** 8 CSS px = 1 cell in both directions (`unit = 0.125`), so a 16px height is 2 rows. Use multiples of 8px. Positions are rounded to whole cells. Font size is ignored; each char is one cell. `@media` is evaluated against 1280x800.
- **Borders:** drawn with `-`, `|`, `+` over a full cell, while a 1px border only reserves 0.125 cell in layout. Add at least `padding: 8px` so text does not overwrite the line.
- **Colour:** background and text colours; translucent colours, `opacity` and shadows are blended (needs the v3 `Tui.os`). Gradients become flat bands. Radii are ignored.
- **Text:** bold, underline, strike. Italic is ignored. Characters outside printable ASCII print as spaces.
- **Images** are skipped (an `<img>` with no image id still shows its placeholder text).
- **Controls** are drawn as text: `[ ]` / `[x]`, `( )` / `(o)`, `<--o-->`, input value; passwords masked (v3 `Paint.os`); progress/meter as colour bars. The select popup and right-click menu are not painted.
- The native input switch and the custom title bar do not apply.
- **To make it interactive (not built):** a terminal input source (raw mode, key decoding), initialising Events without a window, removing the window calls from the key path, Tab order, a focus cursor, and optionally mouse reporting.

## 15. Canvas additions and input limits

- Window frame **[unverified]**: `win.setDecorated(on)`, `setPos(x, y)`, `setSize(w, h)`, `minimize()`, `maximize()`, `restore()`, `isMaximized()`, `cursorScreen(&x, &y)`.
- Clipboard: `win.setClipboard(s)`, `win.clipboardText()` (borrowed, may be nullptr) **[src: Win.os]**. Pen2D inputs use the OS clipboard; only printable ASCII is pasted.
- `typedText()` is derived from key polling with a US layout **[src: Win.os]**: expect no Caps Lock effect, wrong characters on other layouts, no keypad digits, and possible loss of very quick taps.

---

# Part B: reference (v1 text, corrected in v2)

Sources: the `--doc-show standard/1/Canvas.os` listing you pasted, `Tree.os`, `Events.os`, `Root.os`, and the working browser code (`browser/main.os`, `chrome.os`, `inspector.os`, `browser.os`).
This is the older reference; some items are untested or incomplete. Tags:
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
Ui's `input()`, `select()`, checkbox, radio and range still use these internally (`Node.wd`). `button()` no longer does once the v2 Ui patch (Part A, section 10) is applied. A Pen2D widget draws itself ON TOP of the page and ignores most CSS.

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
ui.init(win);                                    // GUI backend; ui.initTui(80, 24) = render-only terminal backend (Part A section 14)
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

- Seen working: `row()`, `box()`, `label(text)`, `button(text)`, `input()`, `progress(v)`, `select()`, `newChild("img")` **[use]**. Also documented in `Root.os`: `panel()`. Full sugar list: `Ui/Api.os`.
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
- **Supported CSS properties:** see Part A section 3 (the full list from `Css/Properties/Property.os`). The inspector's Styles tab marks each declaration `applied`, `UNSUPPORTED`, `invalid` or `overridden`; turn it on with `ui.recordStyles = true` then `root.markStyle()`. **[use]**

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
5. `<select>`: the popup is implemented in the Ui source (`Controls/Popup.os`, `Events` popToggle/popCommit, `Paint.paintPopup`) but I have not seen it verified in an app; the select itself is still a Pen2D widget (square, little CSS). Test before relying on it.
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

## 7. What I still need to fill the [gap]s (v1 list, mostly historical; the TUI is now covered in Part A section 14)
Run these and paste the output (each is a `--doc-show`, or just attach the files):
1. `standard\1\Ui\Api.os` (the whole sugar API: `panel, row, col, grid, checkbox, slider, select, image ...`)
2. `standard\1\Ui\Types.os` and `Constants.os` (`EV_*`, `NK_*`, `CK_*`, `DP_*`, tag table)
3. `standard\1\Ui\Css.os` (the supported property list), `Control.os`, `Popup.os`
4. `standard\1\Canvas.os` again with `--doc-show` (the version I have is older: `wheelX/Y`, `createImageSvg`, `isOpen` are missing)
5. `standard\1\c\glfw.os` (does it already declare `glfwSetDropCallback`?) (file reading is covered now: see 6a)
