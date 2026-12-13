// [emu] examples/programs/gb/emu/ui_helpers.os: UI builders, theme, icon, profile cards. Included by emu.os (textual paste, order matters).
// A real <button> with the "btn" class. With the patched Ui (button = styled box) CSS reaches it fully;
// with the old Ui it still works, only drawn by the native widget.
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

function padBtn(par: UI.Node*, t: char*, w: float, h: float, cls: char*) => UI.Node* {
    let b: UI.Node* = mkBtn(par, t);
    b.width = w;
    b.height = h;
    b.setAttr("class", cls);
    let hi: int = h as int;
    b.setStyle(`line-height: ${hi}px; text-align: center;`);
    return b;
}

function tbBtn(par: UI.Node*, t: char*) => UI.Node* {
    let b: UI.Node* = par.button(t);
    b.setAttr("class", "tbb");
    b.setAttr("data-nodrag", "1");
    return b;
}

function chipOn(n: UI.Node*, on: bool) => void {
    if (on) { n.setAttr("class", "chip on"); } else { n.setAttr("class", "chip"); }
}

function absf(v: float) => float {
    if (v < 0.0) { return 0.0 - v; }
    return v;
}

function cl01(v: float) => float {
    if (v < 0.0) { return 0.0; }
    if (v > 1.0) { return 1.0; }
    return v;
}

// Paints the 24x24 theme icon into ICON: a sun while the theme is dark (click = go light), a moon while it is light.
function paintIcon(light: bool) => void {
    let cr: int = 0xFF;
    let cg: int = 0xC8;
    let cb: int = 0x57;
    if (light) { cr = 0x3B; cg = 0x3F; cb = 0x63; }
    for (let y: int = 0; y < 24; y = y + 1) {
        for (let x: int = 0; x < 24; x = x + 1) {
            let dx: float = (x as float) + 0.5 - 12.0;
            let dy: float = (y as float) + 0.5 - 12.0;
            let d2: float = dx * dx + dy * dy;
            let al: float = 0.0;
            if (light) {
                let cdx: float = dx - 4.0;
                let cdy: float = dy + 3.5;
                let disc: float = cl01((64.0 - d2) / 16.0 + 0.5);
                let cut: float = cl01((49.0 - (cdx * cdx + cdy * cdy)) / 14.0 + 0.5);
                al = disc * (1.0 - cut);
            } else {
                let core: float = cl01((27.0 - d2) / 10.4 + 0.5);
                let ax: float = absf(dx);
                let ay: float = absf(dy);
                let m: float = ax;
                if (ay < m) { m = ay; }
                let axisA: float = cl01(1.3 - m);
                let diagA: float = cl01(1.3 - absf(ax - ay) * 0.7071);
                let rayA: float = axisA;
                if (diagA > rayA) { rayA = diagA; }
                let radial: float = cl01((d2 - 48.0) / 6.0) * cl01((120.0 - d2) / 6.0);
                al = core;
                if (rayA * radial > al) { al = rayA * radial; }
            }
            let i: int = (y * 24 + x) * 4;
            let av: int = (al * 255.0) as int;
            ICON[i] = cr as u8;
            ICON[i + 1] = cg as u8;
            ICON[i + 2] = cb as u8;
            ICON[i + 3] = av as u8;
        }
    }
}

// One rule for the dark theme (d) and one for the light theme (l): adds whichever matches.
function css2(ui: UI.Ui*, light: bool, d: char*, l: char*) => void {
    if (light) { ui.addCss(l); } else { ui.addCss(d); }
}

// Whole stylesheet, in cascade order (later wins at equal specificity). Call again with the other value to switch theme.
function applyTheme(ui: UI.Ui*, root: UI.Node*, light: bool) => void {
    // no clearCss(): that would also drop the TitleBar.os defaults. Later rules win at equal specificity, so re-adding the whole sheet switches theme.
    if (light) { root.style("background-color: #eceef5;"); } else { root.style("background-color: #111118;"); }
    let plat0: int = Sys.platform()[0];
    if (plat0 == 97) {                          // 'a' = "android": keep the title bar clear of the status bar
        TOP_PAD = ANDROID_TOP_PAD;
        let padS: Str.String;
        padS.set("padding-top: ");
        padS.appendInt(TOP_PAD);
        padS.append("px;");
        root.style(padS.cstr());
    }
    css2(ui, light, ".btn { background-color: #2a2a3d; color: #e8e8f0; border-radius: 10px; border: 1px solid #3d3d57; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }", ".btn { background-color: #ffffff; color: #23233a; border-radius: 10px; border: 1px solid #c3c8de; padding: 8px 14px; text-align: center; cursor: pointer; white-space: nowrap; }");
    css2(ui, light, ".btn:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".btn:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    ui.addCss(".primary { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
    ui.addCss(".primary:hover { background-color: #6f8cff; }");
    css2(ui, light, ".mini { background-color: #2a2a3d; color: #e8e8f0; border-radius: 8px; border: 1px solid #3d3d57; padding: 6px 0px; text-align: center; cursor: pointer; }", ".mini { background-color: #ffffff; color: #23233a; border-radius: 8px; border: 1px solid #c3c8de; padding: 6px 0px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".mini:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".mini:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    css2(ui, light, "input { background-color: #1b1b27; color: #ffffff; border-radius: 8px; border: 1px solid #3d3d57; }", "input { background-color: #ffffff; color: #1b1b27; border-radius: 8px; border: 1px solid #c3c8de; }");
    css2(ui, light, "button:hover { background-color: #3f3f58; }", "button:hover { background-color: #e3e6f4; }");
    css2(ui, light, ".gcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 14px; box-shadow: 0px 4px 12px rgba(0,0,0,0.45); cursor: pointer; }", ".gcard { background-color: #ffffff; border: 2px solid #d6d9e8; border-radius: 14px; box-shadow: 0px 4px 12px rgba(30,40,90,0.14); cursor: pointer; }");
    css2(ui, light, ".gcard:hover { background-color: #26263a; }", ".gcard:hover { background-color: #f3f5ff; }");
    ui.addCss(".pgb { border-color: #4a6a2a; }");
    ui.addCss(".pgbc { border-color: #5a3d8a; }");
    ui.addCss(".pgba { border-color: #2a5a9a; }");
    css2(ui, light, ".sel { border-color: #8FA8FF; background-color: #22223a; }", ".sel { border-color: #5B7CFA; background-color: #e6ecff; }");
    css2(ui, light, ".sel:hover { background-color: #22223a; }", ".sel:hover { background-color: #e6ecff; }");
    css2(ui, light, ".chip { background-color: #1f1f2e; color: #b8b8cc; border-radius: 16px; border: 1px solid #34344c; padding: 6px 16px; text-align: center; cursor: pointer; }", ".chip { background-color: #e4e7f2; color: #4a4d68; border-radius: 16px; border: 1px solid #cfd3e6; padding: 6px 16px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".chip:hover { background-color: #2c2c42; }", ".chip:hover { background-color: #d8dcee; }");
    ui.addCss(".on { background-color: #5B7CFA; color: #ffffff; border-color: #5B7CFA; }");
    ui.addCss(".on:hover { background-color: #5B7CFA; }");
    css2(ui, light, ".bar { background-color: #181824; background-image: linear-gradient(180deg, #23233a, #151522); }", ".bar { background-color: #f4f5fa; background-image: linear-gradient(180deg, #ffffff, #e9ebf4); }");
    css2(ui, light, ".bar2 { background-color: #14141e; background-image: linear-gradient(180deg, #181826, #12121c); }", ".bar2 { background-color: #eceef5; background-image: linear-gradient(180deg, #f1f2f8, #e6e8f1); }");
    css2(ui, light, ".padb { background-color: #2b2b44; color: #ffffff; border-radius: 12px; border: 1px solid #4a4a72; padding: 0px; white-space: nowrap; }", ".padb { background-color: #ffffff; color: #23233a; border-radius: 12px; border: 1px solid #b9bfd8; padding: 0px; white-space: nowrap; }");
    css2(ui, light, ".padb:hover { background-color: #36365a; }", ".padb:hover { background-color: #eef1ff; }");
    ui.addCss(".padb:active { background-color: #5B7CFA; }");
    ui.addCss(".abtn { background-color: #8E3B6B; color: #ffffff; border-radius: 38px; border: 2px solid #b05a8c; font-size: 22px; font-weight: bold; padding: 0px; }");
    ui.addCss(".abtn:hover { background-color: #a64a80; }");
    ui.addCss(".abtn:active { background-color: #d9689f; }");
    ui.addCss(".hot { background-color: #5B7CFA; border-color: #8FA8FF; color: #ffffff; }");
    ui.addCss(".hot:hover { background-color: #5B7CFA; }");
    css2(ui, light, ".padpanel { background-color: #14141e; background-image: linear-gradient(180deg, #1a1a2a, #0e0e16); }", ".padpanel { background-color: #e3e6f0; background-image: linear-gradient(180deg, #eef0f7, #dcdfeb); }");
    css2(ui, light, ".pbtn { display: block; background-color: #1b1b27; color: #ffffff; border-radius: 14px; border: 2px solid #34344c; font-size: 20px; margin-bottom: 10px; padding: 14px 0px; text-align: center; cursor: pointer; }", ".pbtn { display: block; background-color: #ffffff; color: #23233a; border-radius: 14px; border: 2px solid #cfd3e6; font-size: 20px; margin-bottom: 10px; padding: 14px 0px; text-align: center; cursor: pointer; }");
    css2(ui, light, ".pbtn:hover { background-color: #2c2c42; border-color: #5B7CFA; }", ".pbtn:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    // profile cards
    css2(ui, light, ".pcard { background-color: #1b1b27; border: 2px solid #2a2a3d; border-radius: 18px; box-shadow: 0px 6px 16px rgba(0,0,0,0.45); cursor: pointer; }", ".pcard { background-color: #ffffff; border: 2px solid #d6d9e8; border-radius: 18px; box-shadow: 0px 6px 16px rgba(30,40,90,0.14); cursor: pointer; }");
    css2(ui, light, ".pcard:hover { background-color: #26263a; border-color: #5B7CFA; }", ".pcard:hover { background-color: #f3f5ff; border-color: #5B7CFA; }");
    css2(ui, light, ".padd { background-color: #14141e; border: 1px solid #2a2a3d; border-radius: 14px; }", ".padd { background-color: #f4f5fa; border: 1px solid #d6d9e8; border-radius: 14px; }");
    // text roles
    css2(ui, light, ".tx { color: #ffffff; }", ".tx { color: #1b1b27; }");
    css2(ui, light, ".dim { color: #9a9ab0; }", ".dim { color: #6b6e88; }");
    css2(ui, light, ".hl { color: #8FA8FF; }", ".hl { color: #3b52c4; }");
    css2(ui, light, ".thumb { background-color: #23232f; }", ".thumb { background-color: #dfe2ee; }");
    css2(ui, light, ".ph { color: #55556a; }", ".ph { color: #a0a4bf; }");
    // title bar (TitleBar.os classes + our compact buttons)
    css2(ui, light, ".tb { background-color: #12121c; background-image: linear-gradient(180deg, #1c1c2c, #12121c); border-bottom: 1px solid #2a2a3d; }", ".tb { background-color: #f6f7fb; background-image: linear-gradient(180deg, #ffffff, #eceef6); border-bottom: 1px solid #d6d9e8; }");
    css2(ui, light, ".tb-title { color: #8FA8FF; font-weight: bold; font-size: 16px; }", ".tb-title { color: #3b52c4; font-weight: bold; font-size: 16px; }");
    css2(ui, light, ".tb-btn { color: #e8e8f0; background-color: #12121c; }", ".tb-btn { color: #23233a; background-color: #f6f7fb; }");
    css2(ui, light, ".tb-btn:hover { background-color: #2c2c42; }", ".tb-btn:hover { background-color: #dfe3f1; }");
    ui.addCss(".tb-close:hover { background-color: #c0392b; color: #ffffff; }");
    css2(ui, light, ".tbb { background-color: #23233a; color: #e8e8f0; border-radius: 7px; border: 1px solid #3d3d57; padding: 3px 9px; font-size: 13px; text-align: center; cursor: pointer; white-space: nowrap; }", ".tbb { background-color: #ffffff; color: #23233a; border-radius: 7px; border: 1px solid #c3c8de; padding: 3px 9px; font-size: 13px; text-align: center; cursor: pointer; white-space: nowrap; }");
    css2(ui, light, ".tbb:hover { background-color: #3a3a58; border-color: #5B7CFA; }", ".tbb:hover { background-color: #eef1ff; border-color: #5B7CFA; }");
    ui.addCss(".tbp { background-color: #5B7CFA; color: #ffffff; border-color: #7f9bff; font-weight: bold; }");
    ui.addCss(".tbp:hover { background-color: #6f8cff; }");
    ui.addCss(".tbicon { padding: 0px; }");
    ui.addCss(".padover .padb { background-color: rgba(43,43,68,0.72); }");
    ui.addCss(".padover .abtn { background-color: rgba(142,59,107,0.78); }");
}

// ---------- profile cards ----------
let INITB: u8[4];

// Avatar background per profile index.
function avStyle(i: int) => char* {
    if (i == 0) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #5B7CFA;"; }
    if (i == 1) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #e0568c;"; }
    if (i == 2) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #2fa86b;"; }
    if (i == 3) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #e08a2f;"; }
    if (i == 4) { return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #8a5be0;"; }
    return "width: 64px; height: 64px; margin-left: 58px; border-radius: 32px; background-color: #2fa0b8;";
}

// First letter of a profile name, upper case, as a C string in INITB ("?" for non-ASCII).
function initialOf(name: char*) => char* {
    let c: int = name[0];
    if (c >= 97 && c <= 122) { c = c - 32; }
    if (c < 33 || c > 126) { c = 63; }
    INITB[0] = c as u8;
    INITB[1] = 0 as u8;
    return INITB as char*;
}


// Places the on-screen pad. Every group is position:absolute inside padRow, so the same nodes serve both layouts:
//   portrait  padRow is a panel of height padH under the picture: [L ... R] / [L2 ... R2 or C buttons] / [d-pad ... A B] / [Select Start]
//   landscape padRow is a transparent overlay over the whole area below the title bar: d-pad left, A/B right, L/R top corners,
//             Select/Start bottom centre. (The picture is centred and uses the full height.)
// wH = height under the title bar, topY = title bar height + status bar pad (landscape overlay offset from the window top).
function layoutPad(padRow: UI.Node*, dpad: UI.Node*, rbox: UI.Node*, mr1: UI.Node*, mr1b: UI.Node*, mr2: UI.Node*, mrC: UI.Node*,
                   wW: int, wH: int, topY: int, padH: int, kind: int, land: bool) => void {
    let sideW: int = wW - 20;
    let cx: int = (wW - 230) / 2;
    let y: int = 8;
    let dY: int = 0; let abY: int = 0; let ssY: int = 0; let l2Y: int = 0;
    if (land) {
        padRow.setAttr("class", "padpanel padover");
        padRow.setStyle(`position: absolute; left: 0px; top: ${topY}px; width: ${wW}px; height: ${wH}px; background-image: none; background-color: rgba(0,0,0,0);`);
        dY = wH - 186; abY = wH - 184; ssY = wH - 60; l2Y = 56;
    } else {
        padRow.setAttr("class", "padpanel");
        padRow.setStyle(`position: relative; height: ${padH}px;`);
        if (kind >= 2) { y = y + 44; }
        if (kind == 3 || kind == 4) { l2Y = y; y = y + 44; }
        dY = y; abY = y; ssY = y + 164 + 6;
    }
    mr1.setStyle(`position: absolute; left: 10px; top: 8px; width: ${sideW}px; justify-content: space-between;`);
    mr1b.setStyle(`position: absolute; left: 10px; top: ${l2Y}px; width: ${sideW}px; justify-content: space-between;`);
    mrC.setStyle(`position: absolute; left: ${cx}px; top: ${l2Y}px;`);
    dpad.setStyle(`position: absolute; left: 10px; top: ${dY}px;`);
    rbox.setStyle(`position: absolute; left: ${wW - 200}px; top: ${abY}px;`);
    mr2.setStyle(`position: absolute; left: ${cx}px; top: ${ssY}px;`);
    padRow.dirty();
}
