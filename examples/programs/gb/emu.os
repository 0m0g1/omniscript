// examples/programs/gb/emu.os
// Omni Emu: emulator front end (library, profiles, on-screen pad, save states, themes). Cores today: Game Boy, Game Boy Color,
// Game Boy Advance, PlayStation and Nintendo 64 (experimental). Each core lists its file types (gbExtensions() etc. in the
// core file); emu/cores.os picks the core from them. A path no core lists is tried as a Game Boy ROM.
// PS1: no disc games or save states yet; basic SPU sound (no reverb). A BIOS at PS1_BIOS is used if present. Keys: Z = cross, X = circle,
// W = triangle, D = square, A / S = L1 / R1, Q / E = L2 / R2. F10 saves a screenshot; debug mode logs speed and PC.
// Adding a core: import it, give it an <name>Extensions() list (add it to emu/cores.os), give it a platform id (setPlat / LPLAT), a ROM loader in loadGame(), a runFrame + video/audio
// branch in the game screen and a saveState/loadState pair (see saveStateFile / loadStateFile). Sound goes through audio_al.os.
//
// Run:    .\bin\Release-windows-x86_64\Osengine.exe examples/programs/gb/emu.os
//         (set ROM_PATH below, pass a ROM as an argument, or type a path in the window and press Enter)
// Build:  .\bin\Release-windows-x86_64\Osengine.exe examples/programs/gb/emu.os --make -o emu.exe
//         then drop a .gb / .gba file onto emu.exe, or run: emu.exe game.gba
//
// Library: opens first; recent games, search, platform filter, favourites, sort, last-frame thumbnails (per profile, see "Data" below).
// Keys:   Defaults below; every key can be rebound per profile on the Controls screen (library title bar > Controls).
//         Arrows = d-pad, Z = A, X = B, Enter = Start, Backspace = Select, A = L, S = R (GBA)
//         P pause, R reset, Tab (hold) fast-forward, C colour palette (GB), M mute, Esc = back to library / quit
//         F5 = save state, F8 = load state (also the Save / Load buttons in the title bar)
//         Library: Up/Down/PgUp/PgDn select, Enter play, wheel scrolls. On-screen Pad button for mouse/touch play.
// Data:   Everything lives in one data folder (nothing is written next to the ROMs any more):
//           <data>/profiles.txt                     profile names
//           <data>/profiles/<n>/library.txt         games, play counts, favourites (n = 1, 2, ...)
//           <data>/profiles/<n>/settings.txt        palette, mute, pad, sort, filter and the key bindings
//           <data>/profiles/<n>/saves/<id>.sav      battery save (GB RAM + MBC3 clock, GBA 128K flash)
//           <data>/profiles/<n>/states/<id>[.sN].state   save states: slot 1..7 plus <id>.auto.state (resume point), whole machine
//           <data>/profiles/<n>/thumbs/<id>.thumb   library thumbnail (and <id>.t<n>.sthumb: the frame of each state)
//         <id> is a 64-bit hash of the ROM's first 16 KB plus its size, so moving or renaming a ROM keeps its saves.
//         <data> is a "data" folder beside the exe (portable). If that cannot be written it falls back to
//         %APPDATA%/OmniEmu. DATA_DIR below overrides both. On first launch old files are copied in
//         (gb_profiles.txt, gb_library*.txt from the launch folder and the .sav/.state/.thumb files next to the ROMs).
// Sound:  44.1 kHz stereo through OpenAL (audio_al.os). GB: four-channel APU. GBA: Direct Sound only.
// Window: custom title bar (Ui.TitleBar from standard/1/Ui/Controls/TitleBar.os; 36 px on desktop, wraps taller on phones); the OS frame is removed. Drag the bar to move, double-click to maximize.
//         Debug mode: run with --debug (or press F9) for console logs and the D / K / I dump keys. Normal runs print nothing.
//         While a game runs the bar also carries the game controls; the sun / moon button at its right end switches light and dark theme.
// Carts:  GB / GBC: no mapper, MBC1, MBC2, MBC3 (+clock), MBC5, up to 2 MB (GBC mode when header 0x143 bit 7 is set). GBA: up to 32 MB.
module Console = import "standard/1/Console.os";
let LOG_EMU: bool = true;     // DEBUG log switch: timing lines ("average ms per frame", "frames + saves took", "starved", "waited"); needs the F9 debug toggle too
module IO = import "standard/1/IO.os";
module Str = import "standard/1/String.os";
module Time = import "standard/1/Time.os";
module C = import "standard/1/Canvas.os";
module GB = import "gb.os";
module GBA = import "gba.os";
module PS1 = import "ps1.os";
module N64 = import "n64.os";               // Nintendo 64 core (n64.os + n64/*.os), kind 4
module UI = import "standard/1/Ui.os";
module Audio = import "audio_al.os";
module D = import "standard/1/Dialogs.os";
module Fs = import "standard/1/Fs.os";
module L = import "standard/1/List.os";
module Sys = import "standard/1/Sys.os";
module Path = import "standard/1/Path.os";
module Zip = import "standard/1/Zip.os";
module CMem = import "standard/1/c/mem.os";
module Perm = import "standard/1/Permissions.os";
module Thr = import "standard/1/Thread.os";


include "examples/programs/gb/emu/settings.os";
include "examples/programs/gb/emu/palettes.os";
include "examples/programs/gb/emu/rom_io.os";
include "examples/programs/gb/emu/data_dir.os";
include "examples/programs/gb/emu/cores.os";
include "examples/programs/gb/emu/core_gb.os";      // new
include "examples/programs/gb/emu/core_gba.os";     // new
include "examples/programs/gb/emu/core_ps1.os";     // new
include "examples/programs/gb/emu/core_n64.os"; 
include "examples/programs/gb/emu/archive.os";
include "examples/programs/gb/emu/game_load.os";
include "examples/programs/gb/emu/library_data.os";
include "examples/programs/gb/emu/keybinds.os";
include "examples/programs/gb/emu/library.os";
include "examples/programs/gb/emu/thumbs.os";
include "examples/programs/gb/emu/states.os";
include "examples/programs/gb/emu/input_map.os";
include "examples/programs/gb/emu/scan.os";
include "examples/programs/gb/emu/browser.os";     // in-app file / folder browser (Android has no system dialog)
include "examples/programs/gb/emu/profiles.os";
include "examples/programs/gb/emu/ui_helpers.os";
include "examples/programs/gb/emu/controls.os";    // data-driven on-screen controls (per-core layouts)
include "examples/programs/gb/emu/audio_debug.os";
include "examples/programs/gb/emu/emu_thread.os";

function argIs(a: char*, b: char*) => bool {
    let i: int = 0;
    while (a[i] != 0 as char && a[i] == b[i]) { i = i + 1; }
    return a[i] == b[i];
}

function hexApp(s: Str.String*, v: i64) => void {
    let hx: char* = "0123456789ABCDEF";
    for (let i: int = 7; i >= 0; i = i - 1) { s.appendChar(hx[((v >> (i * 4)) & 15) as int]); }
}

function main(argc: int, argv: char**) => int {
    Console.setLogging(false);                // a normal app prints nothing: --debug or the Debug button turns logging on
    initPalettes();
    let gb: GB.GameBoy;
    let adv: GBA.GameBoyAdvance;
    let savePath: Str.String;
    let sub: Str.String;

    let toastS: Str.String;
    defaultBinds();
    initDataDir(argc, argv);
    migrateLegacy();
    profilesLoad();
    let startScreen: int = 0;
    startScreen = 2;
    let startPath: char* = ROM_PATH;
    let dbg: bool = false;                    // debug mode: --debug on the command line, F9 toggles while running
    for (let ai: int = 1; ai < argc; ai = ai + 1) {
        let av: char* = argv[ai];
        if (argIs(av, "--debug") || argIs(av, "-debug") || argIs(av, "debug")) { dbg = true; } else { startPath = av; }
    }
    let dbgFromCli: bool = dbg;               // --debug given: show the Debug button in the title bar
    adv.setDebug(dbg);
    if (dbg) { Console.setLogging(true); Console.setCapture(true); }
    if (dbg) { Console.println("emu.os debug mode: F9 toggle, D = OAM dump, K = state dump, I = missing SWI info"); }
    let launchSlot: int = -1;
    let startPending: bool = false;
    let sp0: int = startPath[0];
    if (sp0 != 0) { startPending = true; }

    let app: C.Canvas;
    if (!app.init()) { return 2; }
    let win: C.Win* = app.createWindow("Omni Emu", 800, 620 + TB_H);
    if (win == nullptr) {
        app.quit();
        return 3;
    }

    let ui: UI.Ui;
    ui.init(win);
    let root: UI.Node* = ui.root();
    root.style("background-color: #111118;");

    // ---------- custom title bar (must be the first child of root; removes the OS frame) ----------
    let bar: UI.TitleBar;
    bar.init(&ui, win, root, "Omni Emu");
    let isAndroid: bool = Sys.platform()[0] == 97;
    if (isAndroid) { bar.setMobile(true); ANDROID_BOTTOM_PAD_NOW = ANDROID_BOTTOM_PAD; }          // phone: no window buttons, no drag/resize (the title bar tools get the room)
    applyTheme(&ui, root, false);

    // ---------- title bar content: [library tools] [game tools] [spacer] [theme toggle] ----------
    let tools: UI.Node* = bar.content.row();
    tools.gap = 6.0;
    tools.grow = 1.0;
    let lTools: UI.Node* = tools.row();
    lTools.gap = 6.0;
    lTools.grow = 1.0;
    let searchIn: UI.Node* = lTools.input();
    searchIn.width = 170.0;
    searchIn.height = 26.0;
    searchIn.setAttr("data-nodrag", "1");
    let spH: UI.Node* = lTools.box();
    spH.grow = 1.0;
    let profBtn: UI.Node* = tbBtn(lTools, "Profile");
    let addB: UI.Node* = tbBtn(lTools, "Add game");
    let scanB: UI.Node* = tbBtn(lTools, "Scan folder");
    let ctrlB: UI.Node* = tbBtn(lTools, "Controls");
    let logB: UI.Node* = tbBtn(lTools, "Log");            // debug log screen; only shown while Debug is on
    logB.setAttr("hidden", "hidden");
    addB.setAttr("class", "tbb tbp");

    // ---------- library screen ----------
    let libScr: UI.Node* = root.box();
    let libChips: UI.Node* = libScr.row();
    libChips.gap = 8.0;
    libChips.padding = 8.0;
    libChips.setAttr("class", "bar2");
    libChips.setStyle("flex-wrap: wrap;");
    let cAll: UI.Node* = mkBtn(libChips, "All");
    let cGb: UI.Node* = mkBtn(libChips, "GB");
    let cGbc: UI.Node* = mkBtn(libChips, "GBC");
    let cGba: UI.Node* = mkBtn(libChips, "GBA");
    let cPs1: UI.Node* = mkBtn(libChips, "PS1");
    let cN64: UI.Node* = mkBtn(libChips, "N64");
    let cFav: UI.Node* = mkBtn(libChips, "Fav");
    let spC: UI.Node* = libChips.box();
    spC.grow = 1.0;
    let sortB: UI.Node* = mkBtn(libChips, "Sort: Recent");
    let cntL: UI.Node* = libChips.label("");
    cntL.setStyle("padding: 6px 10px;");
    cntL.setAttr("class", "dim");
    let emptyL: UI.Node* = libScr.label("No games here yet. Use Add game or Scan folder, or clear the filter and search.");
    emptyL.setStyle("font-size: 18px; padding: 40px;");
    emptyL.setAttr("class", "dim");
    let listBox: UI.Node* = libScr.box();
    let gridRows: UI.Node*[6];
    let rowN: UI.Node*[48];
    let favB: UI.Node*[48];
    let rmB: UI.Node*[48];
    let imN: UI.Node*[48];
    let phN: UI.Node*[48];
    let ttlN: UI.Node*[48];
    let chipN: UI.Node*[48];
    let metaN: UI.Node*[48];
    for (let rr: int = 0; rr < 6; rr = rr + 1) {
        let gr: UI.Node* = listBox.row();
        gr.gap = 12.0;
        gr.padding = 6.0;
        gridRows[rr] = gr;
        for (let cc: int = 0; cc < 8; cc = cc + 1) {
            let j: int = rr * 8 + cc;
            let r: UI.Node* = gr.box();
            r.setStyle("width: 190px; height: 222px; padding: 10px;");
            r.setAttr("class", "gcard");
            let th: UI.Node* = r.box();
            th.setStyle("width: 190px; height: 140px; border-radius: 10px; overflow: hidden;");
            th.setAttr("class", "thumb");
            let ph: UI.Node* = th.label("");
            ph.setStyle("font-size: 28px; padding: 50px 60px;");
            ph.setAttr("class", "ph");
            let im: UI.Node* = th.newChild("img");
            let tb: UI.Node* = r.box();
            tb.setStyle("height: 26px; overflow: hidden; padding-top: 6px;");
            let tl: UI.Node* = tb.label("");
            tl.setStyle("font-size: 16px; font-weight: bold; white-space: nowrap;");
            tl.setAttr("class", "tx");
            let mb: UI.Node* = r.box();
            mb.setStyle("height: 22px; overflow: hidden;");
            let meta: UI.Node* = mb.label("");
            meta.setStyle("white-space: nowrap;");
            meta.setAttr("class", "dim");
            let br: UI.Node* = r.row();
            br.gap = 6.0;
            let chip: UI.Node* = br.label("");
            let spc: UI.Node* = br.box();
            spc.grow = 1.0;
            let fb: UI.Node* = mkBtn(br, "Fav");
            fb.width = 56.0;
            let xb: UI.Node* = mkBtn(br, "X");
            xb.width = 34.0;
            xb.setAttr("class", "mini");
            rowN[j] = r;
            favB[j] = fb;
            rmB[j] = xb;
            imN[j] = im;
            phN[j] = ph;
            ttlN[j] = tl;
            chipN[j] = chip;
            metaN[j] = meta;
            TEXI[j] = 0;
            TEXS[j] = -1;
        }
    }

    // ---------- profile screen ----------
    let profScr: UI.Node* = root.box();
    let prRow: UI.Node* = profScr.row();
    let prL: UI.Node* = prRow.box();
    prL.grow = 1.0;
    let prC: UI.Node* = prRow.box();
    prC.width = 440.0;
    let prR: UI.Node* = prRow.box();
    prR.grow = 1.0;
    prC.width = 520.0;
    let prTitle: UI.Node* = prC.label("Who is playing?");
    prTitle.setStyle("display: block; width: 520px; text-align: center; font-size: 32px; font-weight: bold; padding: 40px 0px 6px 0px;");
    prTitle.setAttr("class", "tx");
    let prSub: UI.Node* = prC.label("Pick a profile to open its games, settings and saves.");
    prSub.setStyle("display: block; width: 520px; text-align: center; font-size: 15px; padding: 0px 0px 30px 0px;");
    prSub.setAttr("class", "dim");
    let profBN: UI.Node*[6];
    let profAvN: UI.Node*[6];
    let profInN: UI.Node*[6];
    let profNmN: UI.Node*[6];
    for (let pr: int = 0; pr < 2; pr = pr + 1) {
        let prr: UI.Node* = prC.row();
        prr.gap = 16.0;
        for (let pc: int = 0; pc < 3; pc = pc + 1) {
            let i: int = pr * 3 + pc;
            let card: UI.Node* = prr.box();
            card.setStyle("width: 180px; height: 134px; padding: 18px 0px 0px 0px; margin-bottom: 16px;");
            card.setAttr("class", "pcard");
            let av: UI.Node* = card.box();
            av.setStyle(avStyle(i));
            let ini: UI.Node* = av.label("");
            ini.setStyle("display: block; width: 64px; text-align: center; font-size: 30px; font-weight: bold; color: #ffffff; padding: 14px 0px 0px 0px;");
            let nm: UI.Node* = card.label("");
            nm.setStyle("display: block; width: 180px; height: 24px; text-align: center; font-size: 18px; font-weight: bold; white-space: nowrap; overflow: hidden; padding: 14px 0px 0px 0px;");
            nm.setAttr("class", "tx");
            profBN[i] = card;
            profAvN[i] = av;
            profInN[i] = ini;
            profNmN[i] = nm;
        }
    }
    let prAddBox: UI.Node* = prC.box();
    prAddBox.setStyle("width: 560px; padding: 14px 10px 14px 10px;");
    prAddBox.setAttr("class", "padd");
    let prAddL: UI.Node* = prAddBox.label("Add a profile");
    prAddL.setStyle("display: block; font-size: 14px; padding: 0px 0px 8px 2px;");
    prAddL.setAttr("class", "dim");
    let prAdd: UI.Node* = prAddBox.row();
    prAdd.gap = 10.0;
    let nameIn: UI.Node* = prAdd.input();
    nameIn.width = 380.0;
    let addPB: UI.Node* = mkBtn(prAdd, "Add profile");
    addPB.width = 150.0;
    addPB.setAttr("class", "btn primary");
    let prHint: UI.Node* = prC.label("A new profile starts with the same games, empty stats and its own saves. Up to 6 profiles.");
    prHint.setStyle("display: block; width: 520px; text-align: center; font-size: 13px; padding: 14px 0px;");
    prHint.setAttr("class", "dim");

    // ---------- controls screen (key bindings of the active profile) ----------
    let ctrlScr: UI.Node* = root.box();
    let ctrlHead: UI.Node* = ctrlScr.row();
    ctrlHead.gap = 10.0;
    ctrlHead.padding = 12.0;
    let ctrlBack: UI.Node* = mkBtn(ctrlHead, "< Library");
    let ctrlReset: UI.Node* = mkBtn(ctrlHead, "Reset to defaults");
    let ctrlTitle: UI.Node* = ctrlHead.label("Controls");
    ctrlTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    ctrlTitle.setAttr("class", "tx");
    let ctrlMsg: UI.Node* = ctrlScr.label("");
    ctrlMsg.setStyle("padding: 4px 16px 10px 16px;");
    ctrlMsg.setAttr("class", "dim");
    let ctrlBN: UI.Node*[33];                      // 3 columns x 11 rows: room for NACT (30) actions
    for (let rr: int = 0; rr < 11; rr = rr + 1) {
        let crow: UI.Node* = ctrlScr.row();
        crow.gap = 12.0;
        crow.padding = 4.0;
        for (let cc: int = 0; cc < 3; cc = cc + 1) {
            let cbn: UI.Node* = mkBtn(crow, "");
            cbn.width = 300.0;
            cbn.height = 38.0;
            ctrlBN[rr * 3 + cc] = cbn;
        }
    }

    // ---------- file / folder browser (screen 5; used on Android instead of the Windows dialogs) ----------
    let brScr: UI.Node* = root.box();
    let brHead: UI.Node* = brScr.row();
    brHead.gap = 10.0;
    brHead.padding = 10.0;
    let brBack: UI.Node* = mkBtn(brHead, "Cancel");
    let brUpB: UI.Node* = mkBtn(brHead, "Up");
    let brUse: UI.Node* = mkBtn(brHead, "Use this folder");
    brUse.setAttr("class", "btn tbp");
    let brTitle: UI.Node* = brHead.label("Choose a game");
    brTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    brTitle.setAttr("class", "tx");
    let brQuick: UI.Node* = brScr.row();
    brQuick.gap = 8.0;
    brQuick.padding = 6.0;
    let brAppB: UI.Node* = mkBtn(brQuick, "App folder");
    let brDlB: UI.Node* = mkBtn(brQuick, "Downloads");
    let brRootB: UI.Node* = mkBtn(brQuick, "Phone storage");
    let brAllowB: UI.Node* = mkBtn(brQuick, "Allow file access");
    let brHadAccess: bool = false;
    let brAsked: bool = false;
    let brAccessTick: int = 0;
    let brPathL: UI.Node* = brScr.label("");
    brPathL.setStyle("padding: 4px 16px;");
    brPathL.setAttr("class", "tx");
    let brMsg: UI.Node* = brScr.label("");
    brMsg.setStyle("padding: 2px 16px 8px 16px;");
    brMsg.setAttr("class", "dim");
    let brRowB: UI.Node*[10];
    for (let br: int = 0; br < 10; br = br + 1) {
        let bb: UI.Node* = mkBtn(brScr, "");
        bb.height = 52.0;
        brRowB[br] = bb;
    }
    let brPager: UI.Node* = brScr.row();
    brPager.gap = 10.0;
    brPager.padding = 8.0;
    let brPrev: UI.Node* = mkBtn(brPager, "< Prev");
    let brPageL: UI.Node* = brPager.label("");
    brPageL.setStyle("padding: 8px 12px;");
    brPageL.setAttr("class", "dim");
    let brNext: UI.Node* = mkBtn(brPager, "Next >");

    // ---------- debug log screen (screen 6) ----------
    let lgScr: UI.Node* = root.box();
    let lgHead: UI.Node* = lgScr.row();
    lgHead.gap = 10.0;
    lgHead.padding = 10.0;
    let lgBack: UI.Node* = mkBtn(lgHead, "< Library");
    let lgClear: UI.Node* = mkBtn(lgHead, "Clear");
    let lgOlder: UI.Node* = mkBtn(lgHead, "Older");
    let lgNewer: UI.Node* = mkBtn(lgHead, "Newer");
    let lgTitle: UI.Node* = lgHead.label("Debug log");
    lgTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    lgTitle.setAttr("class", "tx");
    let lgRowL: UI.Node*[40];
    for (let lr: int = 0; lr < 40; lr = lr + 1) {
        let ll: UI.Node* = lgScr.label("");
        ll.setStyle("font-size: 14px; padding: 1px 12px;");
        ll.setAttr("class", "dim");
        lgRowL[lr] = ll;
    }

    // ---------- save states screen ----------
    let stScr: UI.Node* = root.box();
    let stHead: UI.Node* = stScr.row();
    stHead.gap = 10.0;
    stHead.padding = 12.0;
    let stBack: UI.Node* = mkBtn(stHead, "< Game");
    let stResB: UI.Node* = mkBtn(stHead, "Auto-resume: on");
    let stTitle: UI.Node* = stHead.label("Save states");
    stTitle.setStyle("font-size: 22px; font-weight: bold; padding: 6px 12px;");
    stTitle.setAttr("class", "tx");
    let stMsg: UI.Node* = stScr.label("");
    stMsg.setStyle("padding: 4px 16px 10px 16px;");
    stMsg.setAttr("class", "dim");
    let stImN: UI.Node*[8];
    let stPhN: UI.Node*[8];
    let stCardN: UI.Node*[8];
    let stTtlN: UI.Node*[8];
    let stMetaN: UI.Node*[8];
    let stSaveB: UI.Node*[8];
    let stLoadB: UI.Node*[8];
    let stTex: u32[8];
    for (let rr: int = 0; rr < 2; rr = rr + 1) {
        let sgr: UI.Node* = stScr.row();
        sgr.gap = 12.0;
        sgr.padding = 6.0;
        for (let cc: int = 0; cc < 4; cc = cc + 1) {
            let si: int = rr * 4 + cc;
            let sc: UI.Node* = sgr.box();
            sc.setStyle("width: 182px; height: 232px; padding: 8px;");
            sc.setAttr("class", "gcard");
            let sth: UI.Node* = sc.box();
            sth.setStyle("width: 166px; height: 124px; border-radius: 10px; overflow: hidden;");
            sth.setAttr("class", "thumb");
            let sph: UI.Node* = sth.label("");
            sph.setStyle("font-size: 18px; padding: 46px 40px;");
            sph.setAttr("class", "ph");
            let sim: UI.Node* = sth.newChild("img");
            let stb: UI.Node* = sc.box();
            stb.setStyle("height: 26px; overflow: hidden; padding-top: 6px;");
            let stl: UI.Node* = stb.label("");
            stl.setStyle("font-size: 16px; font-weight: bold; white-space: nowrap;");
            stl.setAttr("class", "tx");
            let smb: UI.Node* = sc.box();
            smb.setStyle("height: 22px; overflow: hidden;");
            let smeta: UI.Node* = smb.label("");
            smeta.setStyle("white-space: nowrap;");
            smeta.setAttr("class", "dim");
            let sbr: UI.Node* = sc.row();
            sbr.gap = 6.0;
            let ssv: UI.Node* = mkBtn(sbr, "Save");
            ssv.width = 76.0;
            let sld: UI.Node* = mkBtn(sbr, "Load");
            sld.width = 76.0;
            stCardN[si] = sc;
            stImN[si] = sim;
            stPhN[si] = sph;
            stTtlN[si] = stl;
            stMetaN[si] = smeta;
            stSaveB[si] = ssv;
            stLoadB[si] = sld;
            stTex[si] = 0;
        }
    }

    // ---------- game screen ----------
    let gameScr: UI.Node* = root.box();
    // Game controls live in the title bar too (no second toolbar row)
    let gTools: UI.Node* = tools.row();
    gTools.gap = 6.0;
    gTools.grow = 1.0;
    let backB: UI.Node* = tbBtn(gTools, "< Library");
    let gTitle: UI.Node* = gTools.label("");
    gTitle.grow = 1.0;
    gTitle.setStyle("font-size: 15px; font-weight: bold; padding: 3px 8px; min-width: 0px; overflow: hidden; white-space: nowrap;");
    gTitle.setAttr("class", "tx");
    let pauseB: UI.Node* = tbBtn(gTools, "Pause");
    let resetB: UI.Node* = tbBtn(gTools, "Reset");
    let muteB: UI.Node* = tbBtn(gTools, "Mute");
    let fastB: UI.Node* = tbBtn(gTools, "Fast");
    let palB: UI.Node* = tbBtn(gTools, "Colour");
    let saveB: UI.Node* = tbBtn(gTools, "States");      // opens the save-state slots; the Save / Load keys use the selected slot
    let loadB: UI.Node* = tbBtn(gTools, "Load");
    loadB.setAttr("hidden", "hidden");
    let padB: UI.Node* = tbBtn(gTools, "Pad");
    gTools.setAttr("hidden", "hidden");
    let gSpc: UI.Node* = tools.box();
    gSpc.grow = 1.0;
    let dbgB: UI.Node* = tbBtn(tools, "Debug: off");
    if (dbg) { dbgB.setText("Debug: ON"); }
    let moreB: UI.Node* = tbBtn(tools, "...");        // phone only: shows the tools that do not fit in one row (Reset, Mute, Colour, Debug, Scan, Controls)
    let moreOn: bool = false;
    if (isAndroid) {
        gTitle.setAttr("hidden", "hidden");
        searchIn.width = 110.0;
        resetB.setAttr("hidden", "hidden"); muteB.setAttr("hidden", "hidden"); palB.setAttr("hidden", "hidden");
        dbgB.setAttr("hidden", "hidden"); scanB.setAttr("hidden", "hidden"); ctrlB.setAttr("hidden", "hidden");
    } else {
        moreB.setAttr("hidden", "hidden");
    }
    let sunB: UI.Node* = tools.box();
    sunB.width = 34.0;
    sunB.height = 26.0;
    sunB.setAttr("class", "tbb tbicon");
    sunB.setAttr("data-nodrag", "1");
    let sunIm: UI.Node* = sunB.newChild("img");
    sunIm.setStyle("width: 24px; height: 24px; margin-left: 4px; margin-top: 1px;");
    sunIm.markStyle();
    let gMid: UI.Node* = gameScr.box();
    gMid.height = 400.0;
    // pad panel = column: [centre strip: shoulders, Select/Start] over [d-pad ... A/B]. Two rows so it fits a 480 px wide phone.
    let padRow: UI.Node* = gameScr.box();
    padRow.setAttr("class", "padpanel");
    padRow.setStyle("position: relative;");       // ctlInit/ctlApply (emu/controls.os) fill it with absolutely positioned buttons per core and per orientation
    ctlInit(padRow);                          // button pool + stick; emu/controls.os describes each core's controls and places them
    gameScr.setAttr("hidden", "hidden");
    padRow.setAttr("hidden", "hidden");
    ctrlScr.setAttr("hidden", "hidden");
    brScr.setAttr("hidden", "hidden");
    lgScr.setAttr("hidden", "hidden");
    stScr.setAttr("hidden", "hidden");
    if (startScreen == 2) { libScr.setAttr("hidden", "hidden"); lTools.setAttr("hidden", "hidden"); } else { profScr.setAttr("hidden", "hidden"); gSpc.setAttr("hidden", "hidden"); }

    let snd: Audio.PcmOut;
    let sndOk: bool = snd.open(44100);
    let ctx: EmuCtx;
    ctx.gb = &gb;
    ctx.adv = &adv;
    ctx.snd = &snd;
    ctx.sndOk = sndOk;
    ctx.em.init();
    ctx.am.init();
    ctx.fm.init();
    let th: Thr.Thread;
    let thOk: bool = Thr.spawnThread(emuThread, (&ctx) as void*, &th);
    if (!thOk) { Console.println("Could not start the emulation thread"); }
    let wth: Thr.Thread;
    let wOk: bool = Thr.spawnThread(asWriter, (&ctx) as void*, &wth);
    AS_OK = wOk;
    let droid: bool = false;                 // Android: no system file dialog, use the in-app browser
    let dp0: int = Sys.platform()[0];
    if (dp0 == 97) { droid = true; }
    let brDirty: bool = false;
    let logShown: bool = false;              // Log button visible (Debug on)
    let lgDirty: bool = false;
    let lgOff: int = 0;                      // how many lines up from the newest the log view starts
    let lgSerial: int = -1;
    let brLastRows: int = 0;
    let screen: int = startScreen;           // 0 library, 1 game, 2 profiles
    let kind: int = 0;             // 0 none, 1 GB/GBC, 2 GBA
    let curSlot: int = -1;
    let mute: bool = (G_MUTE != 0);
    let paused: bool = false;
    let fastOn: bool = false;
    let padOn: bool = (G_PAD != 0);
    let pal: int = G_PAL;
    let prevKeys: int = 0;
    let prevKb: int = 0;                    // keyboard-only bits of the last frame (for the pad highlight)
    let img: u32 = 0;
    let acc: double = 0.0;
    let rtcAcc: double = 0.0;
    let saveAcc: double = 0.0;
    let playAcc: double = 0.0;
    let thumbAcc: double = 0.0;
    let toastTxt: char* = "";
    let toastT: double = 0.0;
    let top: int = 0;
    let sel: int = 0;
    let viewDirty: bool = true;
    let profDirty: bool = true;
    let ctrlWait: int = -1;                // action waiting for a key on the Controls screen, -1 = none
    let ctrlDirty: bool = true;
    let stDirty: bool = true;
    let autoAcc: double = 0.0;
    let rebind: bool = true;
    let lastNvis: int = -1;
    let lastCols: int = -1;
    let lastSel: int = -1;
    let lastMid: int = -1;
    let lastPadSig: int = -1;
    let light: bool = false;
    let iconDirty: bool = true;
    let iconId: u32 = 0;
    let last: u64 = Time.monotonicNs();
    let frameS: double = 0.0167427;          // same frame time on both machines
    if (mute) { muteB.setText("Unmute"); }
    if (padOn) { padB.setText("Pad: on"); }

    let dbgFrame: int = 0;
    let wasHidden: bool = false;              // Android: the app is in the background
    while (app.frame()) {
        if (win.isOpen) {
            ui.frame();
            bar.update();
            let pen: C.Pen2D* = win.context2d();
            let now: u64 = Time.monotonicNs();
            let dt: double = ((now - last) as double) / 1000000000.0;
            last = now;
            if (dt > 0.1) { dt = 0.1; }
            let nowS: int = Time.unixSeconds() as int;
            let wW: int = win.width();
            let winH: int = win.height();       // full window height (pen.* coordinates)
            let tbH: int = bar.height();
            let wH: int = winH - tbH - TOP_PAD;   // height below the title bar (all layout maths)
            dbgFrame = dbgFrame + 1;
            if (dbgFrame <= 5 || dbgFrame % 120 == 0) {
                let dm: Str.String;
                dm.set("dbg: frame ");
                dm.appendInt(dbgFrame);
                dm.append(": canvas ");
                dm.appendInt(wW);
                dm.append("x");
                dm.appendInt(winH);
                dm.append(", top pad ");
                dm.appendInt(TOP_PAD);
                dm.append(", screen ");
                dm.appendInt(screen);
                Console.println(dm.cstr());
            }
            let goLib: bool = false;

            if (win.keyPressed(298) || dbgB.clicked) {
                dbg = !dbg;
                if (dbg) { dbgB.setText("Debug: ON"); } else { dbgB.setText("Debug: off"); }
                adv.setDebug(dbg);
                Console.setLogging(dbg);                // off = nothing printed anywhere
                Console.setCapture(dbg);                // on = kept for the Log screen
                ctx.em.lock();
                PS1.ps1SetDebug(dbg);
                N64.n64SetDebug(dbg);
                ctx.em.unlock();
                if (dbg) { toastTxt = "Debug mode ON (see Log in the library)"; } else { toastTxt = "Debug mode off"; }
                toastT = 2.0;
            }
            if (moreB.clicked) {
                moreOn = !moreOn;
                if (moreOn) {
                    resetB.removeAttr("hidden"); muteB.removeAttr("hidden"); palB.removeAttr("hidden");
                    dbgB.removeAttr("hidden"); scanB.removeAttr("hidden"); ctrlB.removeAttr("hidden");
                } else {
                    resetB.setAttr("hidden", "hidden"); muteB.setAttr("hidden", "hidden"); palB.setAttr("hidden", "hidden");
                    dbgB.setAttr("hidden", "hidden"); scanB.setAttr("hidden", "hidden"); ctrlB.setAttr("hidden", "hidden");
                }
            }
            if (sunB.clicked) {
                light = !light;
                applyTheme(&ui, root, light);
                iconDirty = true;
            }
            if (iconDirty) {
                paintIcon(light);
                if (iconId != 0) { pen.freeImage(iconId); }
                iconId = pen.createImage(ICON, 24, 24);
                sunIm.imgId = iconId;
                sunIm.imgW = 24;
                sunIm.imgH = 24;
                sunIm.markStyle();
                iconDirty = false;
            }

            if (startPending && screen == 0) {
                startPending = false;
                launchSlot = libAdd(startPath);
                libSave();
            }

            // ---- start a game ----
            if (launchSlot >= 0 && screen == 0) {
                gameFile(launchSlot, "saves", ".sav", &savePath);
                ctx.em.lock();
                kind = loadGame(&gb, &adv, pathAt(launchSlot), &savePath);
                if (kind == 3) { PS1.ps1SetDebug(dbg); }
                if (kind == 4) { N64.n64SetDebug(dbg); }
                ctx.em.unlock();
                if (kind != 0) {
                    curSlot = launchSlot;
                    ctx.kind.store(kind as i64);
                    ctx.sp = savePath.cstr();
                    ctx.slot.store(curSlot as i64);
                    ctx.applied.store(0);
                    LPLAYS[curSlot] = LPLAYS[curSlot] + 1;
                    LLAST[curSlot] = nowS;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    sndFlush(&ctx);
                    prevKeys = 0;
                    paused = false;
                    pauseB.setText("Pause");
                    acc = 0.0;
                    playAcc = 0.0;
                    thumbAcc = 0.0;
                    saveAcc = 0.0;
                    if (img != 0) { pen.freeImage(img); img = 0; }
                    gTitle.setText(nameAt(curSlot));
                    win.setTitle(nameAt(curSlot));
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gameScr.removeAttr("hidden");
                    gTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    if (padOn) { padRow.removeAttr("hidden"); } else { padRow.setAttr("hidden", "hidden"); }
                    saveB.removeAttr("hidden");
                    lastPadSig = -1;                      // rebuild the on-screen controls for this core
                    screen = 1;
                    STSLOT = 1;
                    autoAcc = 0.0;
                    if (G_RESUME != 0 && stateExists(curSlot, 0)) {
                        if (loadStateFile(curSlot, 0, kind, &gb, &adv) == 1) {
                            // the battery save file is the truth for cart RAM / flash: the Auto state can be up to 20 s older
                            if (kind == 2) {
                                loadGbaSave(&adv, savePath.cstr());
                            } else if (kind == 1 && gb.battery && gb.ramBytes > 0) {
                                let rp0: u8* = gb.ramPtr();
                                for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp0[i] = SAVEBUF[i]; }
                            }
                            gb.audioClear();
                            adv.audioClear();
                            sndFlush(&ctx);
                            acc = 0.0;
                            toastTxt = "Resumed where you left off";
                            toastT = 2.5;
                        }
                    }
                } else {
                    toastTxt = "Could not load that ROM";
                    toastT = 3.0;
                }
                launchSlot = -1;
            }

            if (screen == 2) {
                // ================= PROFILES =================
                if (win.keyPressed(256)) { win.close(); }
                if (profDirty) {
                    for (let i: int = 0; i < 6; i = i + 1) {
                        let pb: UI.Node* = profBN[i];
                        if (i < PCOUNT) {
                            let pnm: UI.Node* = profNmN[i];
                            let pin: UI.Node* = profInN[i];
                            pnm.setText(profName(i));
                            pin.setText(initialOf(profName(i)));
                            pb.removeAttr("hidden");
                        } else {
                            pb.setAttr("hidden", "hidden");
                        }
                    }
                    profDirty = false;
                }
                let chosen: int = -1;
                for (let i: int = 0; i < PCOUNT; i = i + 1) {
                    let pb: UI.Node* = profBN[i];
                    if (pb.clicked) { chosen = i; }
                }
                if (addPB.clicked || nameIn.submitted) {
                    if (PCOUNT < 6) {
                        let nv: char* = nameIn.getValue();
                        let nc: int = nv[0];
                        if (nc == 0) {
                            sub.clear();
                            sub.append("Player ");
                            sub.appendInt(PCOUNT + 1);
                            profSet(PCOUNT, sub.cstr());
                        } else {
                            profSet(PCOUNT, nv);
                        }
                        PCOUNT = PCOUNT + 1;
                        profilesSave();
                        nameIn.setValue("");
                        profDirty = true;
                    } else {
                        toastTxt = "Up to 6 profiles";
                        toastT = 2.5;
                    }
                }
                if (chosen >= 0) {
                    openProfile(chosen);
                    mute = (G_MUTE != 0);
                    pal = G_PAL;
                    padOn = (G_PAD != 0);
                    if (mute) { muteB.setText("Unmute"); } else { muteB.setText("Mute"); }
                    if (padOn) { padB.setText("Pad: on"); } else { padB.setText("Pad"); }
                    clearTex(pen);
                    searchIn.setValue("");
                    profScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 0;
                    top = 0;
                    sel = 0;
                    lastSel = -1;
                    viewDirty = true;
                    rebind = true;
                }
            } else if (screen == 0) {
                // ================= LIBRARY =================
                let typing: bool = searchIn.focus;
                if (win.keyPressed(256)) { win.close(); }

                if (profBtn.clicked) {
                    libSave();
                    screen = 2;
                    profDirty = true;
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    profScr.removeAttr("hidden");
                }
                if (dbg != logShown) {
                    logShown = dbg;
                    if (dbg) { logB.removeAttr("hidden"); } else { logB.setAttr("hidden", "hidden"); }
                }
                if (logB.clicked) {
                    libSave();
                    screen = 6;
                    lgOff = 0;
                    lgDirty = true;
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    lgScr.removeAttr("hidden");
                }
                if (ctrlB.clicked) {
                    libSave();
                    screen = 3;
                    ctrlWait = -1;
                    ctrlDirty = true;
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    ctrlScr.removeAttr("hidden");
                }
                if (cAll.clicked) { G_FILT = -1; viewDirty = true; }
                if (cGb.clicked) { G_FILT = 0; viewDirty = true; }
                if (cGbc.clicked) { G_FILT = 1; viewDirty = true; }
                if (cGba.clicked) { G_FILT = 2; viewDirty = true; }
                if (cPs1.clicked) { G_FILT = 4; viewDirty = true; }
                if (cN64.clicked) { G_FILT = 5; viewDirty = true; }
                if (cFav.clicked) { G_FILT = 3; viewDirty = true; }
                if (sortB.clicked) { G_SORT = (G_SORT + 1) % 3; viewDirty = true; }
                if (searchIn.changed) { viewDirty = true; }

                if ((addB.clicked || scanB.clicked) && droid) {
                    if (addB.clicked) { BR_MODE = 0; brTitle.setText("Choose a game"); brUse.setAttr("hidden", "hidden"); }
                    else { BR_MODE = 1; brTitle.setText("Choose your ROM folder"); brUse.removeAttr("hidden"); }
                    libSave();
                    screen = 5;
                    libScr.setAttr("hidden", "hidden");
                    lTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    brScr.removeAttr("hidden");
                    let bc0: int = BR_PATH[0] as int;
                    if (bc0 == 0) { brSetPath("/sdcard"); }
                    brHadAccess = Perm.hasStorage();
                    if (!brHadAccess && !brAsked) { brAsked = true; Perm.requestStorage(); }   // ask once per run
                    brLoad(brPathC());
                    brDirty = true;
                }
                if (addB.clicked && !droid) {
                    let flt: Str.String;
                    coreFilter(&flt);
                    let pick: char* = D.openFile("Open ROM", "Games", flt.cstr());
                    let pc: int = pick[0];
                    if (pc != 0) {
                        launchSlot = libAdd(pick);
                        libSave();
                        if (launchSlot < 0) { toastTxt = "Library is full (400 games)"; toastT = 3.0; }
                    }
                }
                if (scanB.clicked && !droid) {
                    let fold: char* = D.pickFolder("Choose your ROM folder");
                    let fc: int = fold[0];
                    if (fc != 0) {
                        SKIPPED = 0;
                        let cnt: int = scanFolder(fold, 0);
                        libSave();
                        viewDirty = true;
                        toastTxt = `Added ${cnt} games`;
                        if (SKIPPED > 0) { toastTxt = `Added ${cnt} games, skipped ${SKIPPED} (library full)`; }
                        toastT = 3.0;
                    }
                }
                if (viewDirty) {
                    rebuildView(searchIn.getValue());
                    chipOn(cAll, G_FILT == -1);
                    chipOn(cGb, G_FILT == 0);
                    chipOn(cGbc, G_FILT == 1);
                    chipOn(cGba, G_FILT == 2);
                    chipOn(cPs1, G_FILT == 4);
                    chipOn(cN64, G_FILT == 5);
                    chipOn(cFav, G_FILT == 3);
                    let t5: char* = "Sort: Recent";
                    if (G_SORT == 1) { t5 = "Sort: A-Z"; }
                    if (G_SORT == 2) { t5 = "Sort: Most played"; }
                    sortB.setText(t5);
                    if (VCOUNT == 0) { emptyL.removeAttr("hidden"); } else { emptyL.setAttr("hidden", "hidden"); }
                    cntL.setText(`${VCOUNT} / ${LCOUNT} games   |   Enter = play`);
                    sub.clear();
                    sub.append("Profile: ");
                    sub.append(profName(PROF));
                    profBtn.setText(sub.cstr());
                    top = 0;
                    sel = 0;
                    rebind = true;
                    viewDirty = false;
                    libSave();
                }

                let cols: int = (wW - 12) / 226;
                if (cols > 8) { cols = 8; }
                if (cols < 1) { cols = 1; }
                let rowsVis: int = (wH - LIST_Y) / 258;
                if (rowsVis > 6) { rowsVis = 6; }
                if (rowsVis < 1) { rowsVis = 1; }
                if (cols != lastCols || rowsVis != lastNvis) { lastCols = cols; lastNvis = rowsVis; rebind = true; }
                let nvis: int = cols * rowsVis;
                let totRows: int = (VCOUNT + cols - 1) / cols;
                let maxTop: int = totRows - rowsVis;
                if (maxTop < 0) { maxTop = 0; }

                if (!typing && VCOUNT > 0) {
                    if (win.keyPressed(262)) { sel = sel + 1; }
                    if (win.keyPressed(263)) { sel = sel - 1; }
                    if (win.keyPressed(264)) { sel = sel + cols; }
                    if (win.keyPressed(265)) { sel = sel - cols; }
                    if (win.keyPressed(267)) { sel = sel + nvis; }
                    if (win.keyPressed(266)) { sel = sel - nvis; }
                    if (sel < 0) { sel = 0; }
                    if (sel > VCOUNT - 1) { sel = VCOUNT - 1; }
                    if (win.keyPressed(257)) { launchSlot = VIEW[sel]; }
                }
                let selRow: int = sel / cols;
                if (selRow < top) { top = selRow; rebind = true; }
                if (selRow > top + rowsVis - 1) { top = selRow - rowsVis + 1; rebind = true; }
                let wy: float = win.wheelY();
                if (wy > 0.0 && top > 0) { top = top - 1; rebind = true; }
                if (wy < 0.0 && top < maxTop) { top = top + 1; rebind = true; }
                if (top > maxTop) { top = maxTop; rebind = true; }
                if (top < 0) { top = 0; }
                if (sel < top * cols) { sel = top * cols; }
                if (sel > (top + rowsVis) * cols - 1) { sel = (top + rowsVis) * cols - 1; }
                if (sel > VCOUNT - 1) { sel = VCOUNT - 1; }
                if (sel < 0) { sel = 0; }

                // clicks on cards
                let acted: bool = false;
                for (let rr: int = 0; rr < rowsVis; rr = rr + 1) {
                    for (let cc: int = 0; cc < cols; cc = cc + 1) {
                        let pj: int = rr * 8 + cc;
                        let idx: int = (top + rr) * cols + cc;
                        if (idx < VCOUNT && !acted) {
                            let r: UI.Node* = rowN[pj];
                            let fb: UI.Node* = favB[pj];
                            let xb: UI.Node* = rmB[pj];
                            let slot: int = VIEW[idx];
                            if (fb.clicked) {
                                LFAV[slot] = 1 - LFAV[slot];
                                libSave();
                                acted = true;
                                if (G_FILT == 3) { viewDirty = true; } else { rebind = true; }
                            } else if (xb.clicked) {
                                libRemove(slot);
                                libSave();
                                acted = true;
                                viewDirty = true;
                                toastTxt = "Removed from library (file kept)";
                                toastT = 2.5;
                            } else if (r.clicked) {
                                sel = idx;
                                launchSlot = slot;
                                acted = true;
                            }
                        }
                    }
                }

                if (rebind || sel != lastSel) {
                    for (let rr: int = 0; rr < 6; rr = rr + 1) {
                        let gr: UI.Node* = gridRows[rr];
                        let anyv: bool = false;
                        for (let cc: int = 0; cc < 8; cc = cc + 1) {
                            let j: int = rr * 8 + cc;
                            let r: UI.Node* = rowN[j];
                            let idx: int = (top + rr) * cols + cc;
                            if (rr < rowsVis && cc < cols && idx < VCOUNT) {
                                anyv = true;
                                let slot: int = VIEW[idx];
                                let plat: int = LPLAT[slot];
                                r.removeAttr("hidden");
                                let cls: char* = "gcard pgb";
                                if (plat == 1) { cls = "gcard pgbc"; }
                                if (plat == 2) { cls = "gcard pgba"; }
                                if (plat == 3) { cls = "gcard pps1"; }
                                if (plat == 4) { cls = "gcard pn64"; }
                                if (idx == sel) {
                                    if (plat == 0) { cls = "gcard pgb sel"; }
                                    if (plat == 1) { cls = "gcard pgbc sel"; }
                                    if (plat == 2) { cls = "gcard pgba sel"; }
                                    if (plat == 3) { cls = "gcard pps1 sel"; }
                                    if (plat == 4) { cls = "gcard pn64 sel"; }
                                }
                                r.setAttr("class", cls);
                                let fb: UI.Node* = favB[j];
                                if (LFAV[slot] != 0) { fb.setText("Fav*"); fb.setAttr("class", "mini on"); } else { fb.setText("Fav"); fb.setAttr("class", "mini"); }
                                let tl: UI.Node* = ttlN[j];
                                tl.setText(nameAt(slot));
                                let chip: UI.Node* = chipN[j];
                                let pn: char* = "GB";
                                let cs: char* = "background-color: #7A9A3A; color: #ffffff; padding: 4px 10px; border-radius: 8px;";
                                if (plat == 1) { pn = "GBC"; cs = "background-color: #8E5BD8; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                if (plat == 2) { pn = "GBA"; cs = "background-color: #2F7BD9; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                if (plat == 3) { pn = "PS1"; cs = "background-color: #5A5F6E; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                if (plat == 4) { pn = "N64"; cs = "background-color: #2E8B57; color: #ffffff; padding: 4px 10px; border-radius: 8px;"; }
                                chip.setText(pn);
                                chip.setStyle(cs);
                                sub.clear();
                                fmtAgo(LLAST[slot], nowS, &sub);
                                sub.append(" | ");
                                fmtDur(LSECS[slot], &sub);
                                let mt: UI.Node* = metaN[j];
                                mt.setText(sub.cstr());
                                if (TEXS[j] != slot) {
                                    if (TEXI[j] != 0) { pen.freeImage(TEXI[j]); }
                                    TEXI[j] = loadThumb(slot, pen);
                                    TEXS[j] = slot;
                                }
                                let im: UI.Node* = imN[j];
                                let ph: UI.Node* = phN[j];
                                if (TEXI[j] != 0) {
                                    let ist: char* = "width: 154px; height: 140px; margin-left: 18px;";
                                    let iw: int = 154;
                                    let ih: int = 140;
                                    if (plat == 2) { iw = 190; ih = 127; ist = "width: 190px; height: 127px; margin-top: 7px;"; }
                                    im.imgId = TEXI[j];
                                    im.imgW = iw;
                                    im.imgH = ih;
                                    im.setStyle(ist);
                                    im.markStyle();
                                    im.removeAttr("hidden");
                                    ph.setAttr("hidden", "hidden");
                                } else {
                                    ph.setText(pn);
                                    ph.removeAttr("hidden");
                                    im.setAttr("hidden", "hidden");
                                }
                            } else {
                                r.setAttr("hidden", "hidden");
                            }
                        }
                        if (anyv) { gr.removeAttr("hidden"); } else { gr.setAttr("hidden", "hidden"); }
                    }
                    lastSel = sel;
                    rebind = false;
                }
            } else if (screen == 3) {
                // ================= CONTROLS =================
                let leave: bool = false;
                if (ctrlWait >= 0) {
                    let capKey: int = -1;
                    if (win.keyPressed(256)) {
                        ctrlWait = -1;
                        ctrlDirty = true;
                    } else {
                        for (let kc: int = 32; kc <= 348; kc = kc + 1) {
                            if (capKey < 0 && win.keyPressed(kc)) { capKey = kc; }
                        }
                    }
                    if (capKey == 298) {
                        toastTxt = "F9 is reserved for debug mode, pick another key";
                        toastT = 2.5;
                    } else if (capKey >= 0) {
                        let oldKey: int = BIND[ctrlWait];
                        let swapped: int = -1;
                        for (let k: int = 0; k < NACT; k = k + 1) {
                            if (k != ctrlWait && BIND[k] == capKey) {
                                BIND[k] = oldKey;
                                swapped = k;
                            }
                        }
                        BIND[ctrlWait] = capKey;
                        settingsSave();
                        toastS.clear();
                        toastS.append(actionName(ctrlWait));
                        toastS.append(" = ");
                        keyName(capKey, &toastS);
                        if (swapped >= 0) {
                            toastS.append("   (swapped with ");
                            toastS.append(actionName(swapped));
                            toastS.append(")");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 3.0;
                        ctrlWait = -1;
                        ctrlDirty = true;
                    }
                } else if (win.keyPressed(256) || ctrlBack.clicked) {
                    leave = true;
                }
                for (let i: int = 0; i < NACT; i = i + 1) {
                    let cb: UI.Node* = ctrlBN[i];
                    if (cb.clicked) {
                        ctrlWait = i;
                        ctrlDirty = true;
                    }
                }
                if (ctrlReset.clicked) {
                    defaultBinds();
                    settingsSave();
                    ctrlWait = -1;
                    ctrlDirty = true;
                    toastTxt = "Controls reset to the defaults";
                    toastT = 2.5;
                }
                if (ctrlDirty) {
                    for (let i: int = 0; i < 33; i = i + 1) {
                        let cb: UI.Node* = ctrlBN[i];
                        if (i < NACT) {
                            cb.removeAttr("hidden");
                            sub.clear();
                            sub.append(actionName(i));
                            sub.append(":  ");
                            if (i == ctrlWait) {
                                sub.append("press a key...");
                                cb.setAttr("class", "btn primary");
                            } else {
                                keyName(BIND[i], &sub);
                                cb.setAttr("class", "btn");
                            }
                            cb.setText(sub.cstr());
                        } else {
                            cb.setAttr("hidden", "hidden");
                        }
                    }
                    if (ctrlWait >= 0) {
                        sub.clear();
                        sub.append("Press the new key for ");
                        sub.append(actionName(ctrlWait));
                        sub.append("   (Esc cancels)");
                        ctrlMsg.setText(sub.cstr());
                    } else {
                        sub.clear();
                        sub.append("Profile: ");
                        sub.append(profName(PROF));
                        sub.append("   |   Click an action, then press the key to use. A key that is already in use is swapped.");
                        ctrlMsg.setText(sub.cstr());
                    }
                    ctrlDirty = false;
                }
                if (leave) {
                    ctrlWait = -1;
                    ctrlScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 0;
                    rebind = true;
                    lastSel = -1;
                }
            } else if (screen == 5) {
                // ================= FILE BROWSER (Android) =================
                let brLeave: bool = false;
                if (win.keyPressed(256) || brBack.clicked) { brLeave = true; }
                if (brAllowB.clicked) { Perm.requestStorage(); }
                // the answer arrives while the system page is open: reload the folder when access changes
                if (!brHadAccess) {
                    brAccessTick = brAccessTick + 1;
                    if (brAccessTick >= 30) {
                        brAccessTick = 0;
                        if (Perm.hasStorage()) { brHadAccess = true; brLoad(brPathC()); brDirty = true; }
                    }
                }
                if (brHadAccess) { brAllowB.setAttr("hidden", "hidden"); } else { brAllowB.removeAttr("hidden"); }
                if (brUpB.clicked) { brGoUp(); brLoad(brPathC()); brDirty = true; }
                if (brAppB.clicked) { brLoad("/sdcard/Android/data/com.omniscript.emu/files"); brDirty = true; }
                if (brDlB.clicked) { brLoad("/sdcard/Download"); brDirty = true; }
                if (brRootB.clicked) { brLoad("/sdcard"); brDirty = true; }
                let brRows: int = (wH - 330) / 60;
                if (brRows > 10) { brRows = 10; }
                if (brRows < 3) { brRows = 3; }
                if (brRows != brLastRows) { brLastRows = brRows; brDirty = true; }
                let brPages: int = (BR_N + brRows - 1) / brRows;
                if (brPages < 1) { brPages = 1; }
                if (BR_PAGE > brPages - 1) { BR_PAGE = brPages - 1; brDirty = true; }
                let bwy: float = win.wheelY();
                if ((bwy > 0.0 || brPrev.clicked) && BR_PAGE > 0) { BR_PAGE = BR_PAGE - 1; brDirty = true; }
                if ((bwy < 0.0 || brNext.clicked) && BR_PAGE < brPages - 1) { BR_PAGE = BR_PAGE + 1; brDirty = true; }
                let brClick: int = -1;
                for (let bi: int = 0; bi < 10; bi = bi + 1) {
                    let bn: UI.Node* = brRowB[bi];
                    if (bn.clicked && bi < brRows && BR_PAGE * brRows + bi < BR_N) { brClick = BR_PAGE * brRows + bi; }
                }
                if (brClick >= 0) {
                    let bord: int = BR_ORD[brClick];
                    let bfull: Str.String;
                    bfull.set(brPathC());
                    let blen: int = bfull.len as int;
                    if (blen > 0 && (BR_PATH[blen - 1] as int) != 47) { bfull.append("/"); }
                    bfull.append(brNameC(bord));
                    if ((BR_ISDIR[bord] as int) != 0) {
                        brLoad(bfull.cstr());
                        brDirty = true;
                    } else if (isZipPath(bfull.cstr()) && zipPlat(bfull.cstr()) < 0) {
                        brMsg.setText("No .gb, .gbc or .gba file in this zip.");
                    } else {
                        launchSlot = libAdd(bfull.cstr());
                        libSave();
                        if (launchSlot < 0) { toastTxt = "Library is full (400 games)"; toastT = 3.0; }
                        brLeave = true;
                    }
                }
                if (brUse.clicked && BR_MODE == 1) {
                    SKIPPED = 0;
                    let bcnt: int = scanFolder(brPathC(), 0);
                    libSave();
                    toastTxt = `Added ${bcnt} games`;
                    if (SKIPPED > 0) { toastTxt = `Added ${bcnt} games, skipped ${SKIPPED} (library full)`; }
                    toastT = 3.0;
                    brLeave = true;
                }
                if (brDirty && !brLeave) {
                    brPathL.setText(brPathC());
                    if (!BR_OK) {
                        brMsg.setText("Can't open this folder. Tap Allow file access, turn it on, then come back.");
                    } else if (BR_N == 0 && BR_MODE == 0) {
                        brMsg.setText("No games or folders here.");
                    } else if (BR_N == 0) {
                        brMsg.setText("No folders here. Tap Use this folder to scan this one.");
                    } else if (BR_MODE == 0) {
                        brMsg.setText("Tap a folder to open it, or a game to add and play it.");
                    } else {
                        brMsg.setText("Open the folder that holds your games, then tap Use this folder.");
                    }
                    let bpg: Str.String;
                    bpg.set("Page ");
                    bpg.appendInt(BR_PAGE + 1);
                    bpg.append(" of ");
                    bpg.appendInt(brPages);
                    brPageL.setText(bpg.cstr());
                    for (let bi: int = 0; bi < 10; bi = bi + 1) {
                        let bn: UI.Node* = brRowB[bi];
                        let bidx: int = BR_PAGE * brRows + bi;
                        if (bi < brRows && bidx < BR_N) {
                            let bo: int = BR_ORD[bidx];
                            let lab: Str.String;
                            if ((BR_ISDIR[bo] as int) != 0) { lab.set("[ ] "); } else { lab.set(""); }
                            lab.append(brNameC(bo));
                            bn.setText(lab.cstr());
                            bn.width = (wW - 40) as float;
                            bn.removeAttr("hidden");
                        } else {
                            bn.setAttr("hidden", "hidden");
                        }
                    }
                    brDirty = false;
                }
                if (brLeave) {
                    brScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 0;
                    rebind = true;
                    lastSel = -1;
                    viewDirty = true;
                    brDirty = false;
                }
            } else if (screen == 6) {
                // ================= DEBUG LOG =================
                let lgLeave: bool = false;
                if (win.keyPressed(256) || lgBack.clicked) { lgLeave = true; }
                if (lgClear.clicked) { Console.logClear(); lgOff = 0; lgDirty = true; }
                let lgRows: int = (wH - 150) / 24;
                if (lgRows > 40) { lgRows = 40; }
                if (lgRows < 5) { lgRows = 5; }
                let lgTotal: int = Console.logCount();
                let lgMaxOff: int = lgTotal - lgRows;
                if (lgMaxOff < 0) { lgMaxOff = 0; }
                let lgWy: float = win.wheelY();
                if (lgOlder.clicked || lgWy > 0.0) { lgOff = lgOff + lgRows / 2; lgDirty = true; }
                if (lgNewer.clicked || lgWy < 0.0) { lgOff = lgOff - lgRows / 2; lgDirty = true; }
                if (lgOff > lgMaxOff) { lgOff = lgMaxOff; }
                if (lgOff < 0) { lgOff = 0; }
                if (Console.logSerial() != lgSerial) { lgDirty = true; }
                if (lgDirty && !lgLeave) {
                    lgSerial = Console.logSerial();
                    let lgEnd: int = lgTotal - lgOff;
                    let lgFirst: int = lgEnd - lgRows;
                    if (lgFirst < 0) { lgFirst = 0; }
                    for (let lr: int = 0; lr < 40; lr = lr + 1) {
                        let ln: UI.Node* = lgRowL[lr];
                        let li: int = lgFirst + lr;
                        if (lr < lgRows && li < lgEnd) {
                            ln.setText(Console.logLine(li));
                            ln.removeAttr("hidden");
                        } else {
                            ln.setAttr("hidden", "hidden");
                        }
                    }
                    lgDirty = false;
                }
                if (lgLeave) {
                    lgScr.setAttr("hidden", "hidden");
                    libScr.removeAttr("hidden");
                    lTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 0;
                    rebind = true;
                    lastSel = -1;
                    viewDirty = true;
                }
            } else if (screen == 4) {
                // ================= SAVE STATES =================
                let stLeave: bool = false;
                if (win.keyPressed(256) || stBack.clicked) { stLeave = true; }
                if (stResB.clicked) {
                    if (G_RESUME != 0) { G_RESUME = 0; } else { G_RESUME = 1; }
                    settingsSave();
                    stDirty = true;
                }
                for (let i: int = 0; i < 8; i = i + 1) {
                    let sb: UI.Node* = stSaveB[i];
                    let lb: UI.Node* = stLoadB[i];
                    if (sb.clicked) {
                        STSLOT = i;
                        toastS.clear();
                        ctx.em.lock();
                        let ss2: bool = saveStateFile(curSlot, i, kind, &gb, &adv);
                        ctx.em.unlock();
                        if (ss2) {
                            toastS.append("Saved to ");
                            slotLabel(i, &toastS);
                        } else {
                            toastS.append("Could not save the state");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 2.0;
                        stDirty = true;
                    }
                    if (lb.clicked) {
                        ctx.em.lock();
                        let lr2: int = loadStateFile(curSlot, i, kind, &gb, &adv);
                        if (lr2 == 1) {
                            gb.audioClear();
                            adv.audioClear();
                        }
                        ctx.em.unlock();
                        toastS.clear();
                        if (lr2 == 1) {
                            STSLOT = i;
                            sndFlush(&ctx);
                            acc = 0.0;
                            toastS.append("Loaded ");
                            slotLabel(i, &toastS);
                            stLeave = true;
                        } else if (lr2 == 0) {
                            slotLabel(i, &toastS);
                            toastS.append(" is empty");
                        } else {
                            toastS.append("That state file does not fit this game");
                        }
                        toastTxt = toastS.cstr();
                        toastT = 2.5;
                    }
                }
                if (stDirty && !stLeave) {
                    for (let i: int = 0; i < 8; i = i + 1) {
                        if (stTex[i] != 0) { pen.freeImage(stTex[i]); }
                        stTex[i] = loadStateThumb(curSlot, i, pen);
                        let stWhen: int = ST_WHEN;
                        let has: bool = stateExists(curSlot, i);
                        let scard: UI.Node* = stCardN[i];
                        if (i == STSLOT) { scard.setAttr("class", "gcard pgb sel"); } else { scard.setAttr("class", "gcard"); }
                        sub.clear();
                        slotLabel(i, &sub);
                        if (i == STSLOT) { sub.append("  (quick)"); }
                        let stl2: UI.Node* = stTtlN[i];
                        stl2.setText(sub.cstr());
                        sub.clear();
                        if (!has) {
                            sub.append("Empty");
                        } else if (stWhen > 0) {
                            fmtAgo(stWhen, nowS, &sub);
                        } else {
                            sub.append("Saved");
                        }
                        let smt: UI.Node* = stMetaN[i];
                        smt.setText(sub.cstr());
                        let sim2: UI.Node* = stImN[i];
                        let sph2: UI.Node* = stPhN[i];
                        if (stTex[i] != 0) {
                            let ist: char* = "width: 138px; height: 124px; margin-left: 14px;";
                            let iw: int = 138;
                            let ih: int = 124;
                            if (kind == 2) { ist = "width: 166px; height: 111px; margin-top: 6px;"; iw = 166; ih = 111; }
                            sim2.imgId = stTex[i];
                            sim2.imgW = iw;
                            sim2.imgH = ih;
                            sim2.setStyle(ist);
                            sim2.markStyle();
                            sim2.removeAttr("hidden");
                            sph2.setAttr("hidden", "hidden");
                        } else {
                            if (has) { sph2.setText("No preview"); } else { sph2.setText("Empty"); }
                            sph2.removeAttr("hidden");
                            sim2.setAttr("hidden", "hidden");
                        }
                    }
                    if (G_RESUME != 0) { stResB.setText("Auto-resume: on"); } else { stResB.setText("Auto-resume: off"); }
                    stMsg.setText("Save writes the current game into a slot, Load restores it. The quick keys use the slot marked (quick). Auto is the resume point.");
                    stDirty = false;
                }
                if (stLeave) {
                    for (let i: int = 0; i < 8; i = i + 1) {
                        if (stTex[i] != 0) { pen.freeImage(stTex[i]); }
                        stTex[i] = 0;
                    }
                    stScr.setAttr("hidden", "hidden");
                    gameScr.removeAttr("hidden");
                    gTools.removeAttr("hidden");
                    gSpc.setAttr("hidden", "hidden");
                    screen = 1;
                    acc = 0.0;
                    prevKeys = 0;
                }
            } else {
                // ================= GAME =================
                if (win.keyPressed(256) || backB.clicked) { goLib = true; }

                if (pauseB.clicked || win.keyPressed(BIND[13])) {
                    paused = !paused;
                    if (paused) { pauseB.setText("Resume"); } else { pauseB.setText("Pause"); }
                    if (paused) {
                        ctx.em.lock();
                        flushSave(&gb, &adv, kind, savePath.cstr(), false);
                        ctx.em.unlock();
                    }
                }
                if (resetB.clicked || win.keyPressed(BIND[14])) {
                    ctx.em.lock();
                    if (kind == 4) {
                        if (!n64Start(pathAt(curSlot))) { toastTxt = "Could not restart"; toastT = 2.0; }
                        else { loadN64Save(savePath.cstr()); N64.n64SetDebug(dbg); }
                    } else if (kind == 3) {
                        if (!psStart(pathAt(curSlot))) { toastTxt = "Could not restart"; toastT = 2.0; }
                        PS1.ps1SetDebug(dbg);
                    } else if (kind == 2) {
                        adv.reset();
                    } else {
                        syncSave(&gb, savePath.cstr(), false);
                        gb.reset();
                        if (gb.battery && gb.ramBytes > 0) {
                            let rp: u8* = gb.ramPtr();
                            for (let i: int = 0; i < gb.ramBytes; i = i + 1) { rp[i] = SAVEBUF[i]; }
                        }
                    }
                    ctx.applied.store(0);
                    ctx.em.unlock();
                    sndFlush(&ctx);
                    prevKeys = 0;
                }
                if (muteB.clicked || win.keyPressed(BIND[15])) {
                    mute = !mute;
                    if (mute) { muteB.setText("Unmute"); G_MUTE = 1; } else { muteB.setText("Mute"); G_MUTE = 0; }
                }
                if (fastB.clicked) {
                    fastOn = !fastOn;
                    if (fastOn) { fastB.setText("Normal"); } else { fastB.setText("Fast"); }
                }
                if (palB.clicked || win.keyPressed(BIND[16])) {
                    pal = (pal + 1) % 4;
                    G_PAL = pal;
                }
                if (padB.clicked) {
                    padOn = !padOn;
                    if (padOn) {
                        padB.setText("Pad: on");
                        padRow.removeAttr("hidden");
                        G_PAD = 1;
                    } else {
                        padB.setText("Pad");
                        padRow.setAttr("hidden", "hidden");
                        G_PAD = 0;
                    }
                }

                if ((kind == 3 || kind == 4) && win.keyPressed(299)) {
                    let shp: Str.String;
                    dataRoot(&shp);
                    shp.append("/ps1_shot.bmp");
                    ctx.fm.lock();
                    let shotOk: bool = psShot(shp.cstr());
                    ctx.fm.unlock();
                    if (shotOk) {
                        toastTxt = "Screenshot: ps1_shot.bmp in the data folder";
                        Console.println(shp.cstr());
                    } else {
                        toastTxt = "Could not save the screenshot";
                    }
                    toastT = 3.0;
                }
                if (saveB.clicked) {
                    screen = 4;
                    stDirty = true;
                    gameScr.setAttr("hidden", "hidden");
                    gTools.setAttr("hidden", "hidden");
                    gSpc.removeAttr("hidden");
                    stScr.removeAttr("hidden");
                }
                if (win.keyPressed(BIND[11])) {
                    ctx.em.lock();
                    let qs: bool = saveStateFile(curSlot, STSLOT, kind, &gb, &adv);
                    ctx.em.unlock();
                    if (qs) {
                        toastS.clear();
                        toastS.append("State saved to ");
                        slotLabel(STSLOT, &toastS);
                        toastS.append(" (");
                        keyName(BIND[12], &toastS);
                        toastS.append(" loads it)");
                        toastTxt = toastS.cstr();
                    } else {
                        toastTxt = "Could not save the state";
                    }
                    toastT = 2.0;
                }
                if (win.keyPressed(BIND[12])) {
                    ctx.em.lock();
                    let lr: int = loadStateFile(curSlot, STSLOT, kind, &gb, &adv);
                    if (lr == 1) {
                        gb.audioClear();
                        adv.audioClear();
                    }
                    ctx.em.unlock();
                    if (lr == 1) {
                        sndFlush(&ctx);
                        acc = 0.0;
                        toastS.clear();
                        toastS.append("State loaded from ");
                        slotLabel(STSLOT, &toastS);
                        toastTxt = toastS.cstr();
                    } else if (lr == 0) {
                        toastS.clear();
                        slotLabel(STSLOT, &toastS);
                        toastS.append(" is empty (");
                        keyName(BIND[11], &toastS);
                        toastS.append(" saves to it)");
                        toastTxt = toastS.cstr();
                    } else {
                        toastTxt = "That state file does not fit this game";
                    }
                    toastT = 2.5;
                }

                // picture size: largest fit between the toolbar and the pad
                let padH: int = 0;
                // landscape (aspect > 1.5, a phone on its side): the pad floats over the picture's black side bars, so it needs no height
                let land: bool = (wW * 10 > wH * 15);
                if (padOn && !land) { padH = ctlPortraitH(kind) + ANDROID_BOTTOM_PAD_NOW; }
                let padSig: int = wW * 3 + wH * 1009 + kind * 31 + tbH * 7 + padH;
                if (land) { padSig = padSig + 1; }
                if (padSig != lastPadSig) {
                    lastPadSig = padSig;
                    ctlApply(padRow, kind, wW, wH, tbH + TOP_PAD, ANDROID_BOTTOM_PAD_NOW, land);
                }
                let midH: int = wH - padH;
                if (midH < 40) { midH = 40; }
                if (midH != lastMid) {
                    lastMid = midH;
                    gMid.height = midH as float;
                    gMid.dirty();
                }
                let scrW: int = 160;
                let scrH: int = 144;
                if (kind == 2) { scrW = 240; scrH = 160; }
                if (kind == 3 || kind == 4) { scrW = 320; scrH = 240; }    // 4:3 whatever the PS1 / N64 resolution is
                let areaW: float = wW as float;
                let areaH: float = midH as float;
                let sc: float = (areaW - 16.0) / (scrW as float);      // 8px margin each side: the 6px bezel is drawn outside the picture
                let scY: float = (areaH - 16.0) / (scrH as float);
                if (scY < sc) { sc = scY; }
                let w: float = (scrW as float) * sc;
                let h: float = (scrH as float) * sc;
                let ox: float = (areaW - w) / 2.0;
                let oy: float = ((tbH + TOP_PAD) as float) + (areaH - h) / 2.0;

                if (kind == 2 && dbg && win.keyPressed(68)) { adv.dumpOam(); }
                if (kind == 2 && dbg && win.keyPressed(75)) { adv.dumpState(); }
                if (kind == 2 && dbg && win.keyPressed(73)) { Console.print("last missing swi: "); Console.print(adv.lastSwi); Console.print("  missed calls: "); Console.println(adv.swiMiss); }
                let nkeys: int = 8;
                if (kind >= 2) { nkeys = 10; }
                let cur: int = 0;
                for (let u: int = 0; u < NACT; u = u + 1) {
                    let nb0: int = nativeBit(kind, u);          // -1 for the non-button actions 10..16
                    if (nb0 >= 0 && win.keyDown(BIND[u])) { cur = cur | (1 << nb0); }
                }
                if (kind == 4) {                              // analog stick = bits 16-19 (right, left, up, down)
                    if (win.keyDown(BIND[0])) { cur = cur | 65536; }
                    if (win.keyDown(BIND[1])) { cur = cur | 131072; }
                    if (win.keyDown(BIND[2])) { cur = cur | 262144; }
                    if (win.keyDown(BIND[3])) { cur = cur | 524288; }
                }
                G_MOUSE = win.mouseDown();
                let kb: int = cur;
                if (padOn && kb != prevKb) {
                    // light up the on-screen button while its keyboard key is held
                    let kchg: int = kb ^ prevKb;
                    for (let u: int = 0; u < NACT; u = u + 1) {
                        let nb: int = nativeBit(kind, u);
                        if (nb >= 0 && (kchg & (1 << nb)) != 0) {
                            let hn: UI.Node* = PADN[u];
                            let b0: char* = "padb";
                            let h0: char* = "padb hot";
                            if (u == 4 || u == 5 || u == 17 || u == 18) { b0 = "abtn"; h0 = "abtn hot"; }
                            if (hn != nullptr) {
                                if ((kb & (1 << nb)) != 0) { hn.setAttr("class", h0); } else { hn.setAttr("class", b0); }
                            }
                        }
                    }
                }
                prevKb = kb;
                if (padOn) {
                    cur = cur | ctlInput(kind, win, win.mousePressed(), win.mouseDown());
                }
                ctx.keys.store(cur as i64);
                prevKeys = cur;

                let fast: bool = fastOn || win.keyDown(BIND[10]);
                ctx.fast.store(b2i(fast));
                ctx.paused.store(b2i(paused));
                ctx.mute.store(b2i(mute));
                ctx.log.store(b2i(dbg));
                if (ctx.toast.load() != 0) {
                    ctx.toast.store(0);
                    toastTxt = "Game saved";
                    toastT = 1.5;
                }

                // play time (the emulation thread does the battery save and the Auto state)
                if (!paused) { playAcc = playAcc + dt; }
                if (playAcc >= 1.0) {
                    let ps: int = playAcc as int;
                    LSECS[curSlot] = LSECS[curSlot] + ps;
                    playAcc = playAcc - (ps as double);
                }
                thumbAcc = thumbAcc + dt;
                if (thumbAcc >= 60.0) {
                    thumbAcc = 0.0;
                    ctx.em.lock();
                    saveThumb(curSlot, kind, &gb, &adv);
                    ctx.em.unlock();
                    libSave();
                }

                // the previous frame's image was already presented: free it, then make this one
                if (img != 0) { pen.freeImage(img); }
                if (kind == 3 || kind == 4) { ctx.fm.lock(); } else { ctx.em.lock(); }
                if (kind == 3 || kind == 4) {
                    img = pen.createImage(PSSHOW, PSW, PSH);
                } else if (kind == 2) {
                    img = pen.createImage(adv.framebuffer(), 240, 160);   // already RGBA
                } else if (gb.cgb) {
                    img = pen.createImage(gb.framebufferRgba(), 160, 144);   // Game Boy Color: already RGBA
                } else {
                    let fb: u8* = gb.framebuffer();
                    let po: int = pal * 12;
                    for (let i: int = 0; i < 23040; i = i + 1) {
                        let sv: int = fb[i];
                        let o: int = i * 4;
                        let q: int = po + sv * 3;
                        PIX[o] = PAL[q];
                        PIX[o + 1] = PAL[q + 1];
                        PIX[o + 2] = PAL[q + 2];
                        PIX[o + 3] = 255 as u8;
                    }
                    img = pen.createImage(PIX, 160, 144);
                }
                if (kind == 3 || kind == 4) { ctx.fm.unlock(); } else { ctx.em.unlock(); }
                pen.fillRect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 0x000000FF);
                if (light) { pen.rect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 1.0, 0xB9BFD8FF); } else { pen.rect(ox - 6.0, oy - 6.0, w + 12.0, h + 12.0, 1.0, 0x34344CFF); }
                pen.image(img, ox, oy, w, h);
                if (paused) { pen.textScaled(ox + 10.0, oy + 8.0, "PAUSED", 0xFFFFFFFF, 2.0); }
                if (dbg && kind == 3) {
                    let ds: Str.String;
                    ds.append("PS1 frame ");
                    ds.appendInt(PS1.ps1Frames());
                    ds.append("  PC ");
                    ds.append(PS1.ps1PcStr());
                    ds.append("  ");
                    ds.appendInt(PSW);
                    ds.append("x");
                    ds.appendInt(PSH);
                    pen.fillRect(ox, oy + h - 22.0, w, 22.0, 0x000000C0);
                    pen.text(ox + 6.0, oy + h - 18.0, ds.cstr(), 0x00FF00FF);
                }
                if (kind == 4 && N64.n64Halted()) {
                    pen.fillRect(ox, oy + h - 22.0, w, 22.0, 0x000000C0);
                    pen.text(ox + 6.0, oy + h - 18.0, "N64 core stopped: unfinished feature, the console says which", 0xFF5050FF);
                } else if (dbg && kind == 4) {
                    let ns: Str.String;
                    ns.append("N64 frame ");
                    ns.appendInt(N64.n64Frames());
                    ns.append("  PC ");
                    ns.append(N64.n64PcStr());
                    ns.append("  ");
                    ns.appendInt(PSW);
                    ns.append("x");
                    ns.appendInt(PSH);
                    pen.fillRect(ox, oy + h - 22.0, w, 22.0, 0x000000C0);
                    pen.text(ox + 6.0, oy + h - 18.0, ns.cstr(), 0x00FF00FF);
                }

                if (goLib) {
                    ctx.em.lock();
                    ctx.run.store(0);
                    ctx.kind.store(0);
                    flushSave(&gb, &adv, kind, savePath.cstr(), true);
                    if (G_RESUME != 0) { saveStateFile(curSlot, 0, kind, &gb, &adv); }
                    saveThumb(curSlot, kind, &gb, &adv);
                    ctx.em.unlock();
                    LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
                    playAcc = 0.0;
                    libSave();
                    gb.audioClear();
                    adv.audioClear();
                    sndFlush(&ctx);
                    kind = 0;
                    curSlot = -1;
                    screen = 0;
                    paused = false;
                    if (img != 0) { pen.freeImage(img); img = 0; }
                    clearTex(pen);
                    gameScr.setAttr("hidden", "hidden");
                    gTools.setAttr("hidden", "hidden");
                    gSpc.setAttr("hidden", "hidden");
                    lTools.removeAttr("hidden");
                    libScr.removeAttr("hidden");
                    win.setTitle("Omni Emu");
                    viewDirty = true;
                }
            }

            // Android takes the window away (size 0 x 0) when you leave the app: stop emulating, so it is silent there,
            // and write the battery save in case the system closes the app while it is in the background.
            let plat1: int = Sys.platform()[0];
            let hidden: bool = plat1 == 97 && (wW <= 0 || winH <= 0);       // 'a' = "android"
            if (screen == 1 && kind != 0 && !hidden) { ctx.run.store(1); } else { ctx.run.store(0); }
            if (hidden && !wasHidden && kind != 0) {
                ctx.em.lock();
                flushSave(&gb, &adv, kind, savePath.cstr(), true);
                ctx.em.unlock();
            }
            wasHidden = hidden;

            if (toastT > 0.0) {
                toastT = toastT - dt;
                let tw2: float = pen.textWidth(toastTxt, 1.0);
                let tx: float = ((wW as float) - tw2) / 2.0;
                let ty: float = (winH - 40) as float;
                if (light) { pen.fillRect(tx - 12.0, ty - 6.0, tw2 + 24.0, 28.0, 0x2B2F4AF0); } else { pen.fillRect(tx - 12.0, ty - 6.0, tw2 + 24.0, 28.0, 0x181824F0); }
                pen.fillRect(tx - 12.0, ty - 6.0, 4.0, 28.0, 0x5B7CFAFF);
                pen.text(tx, ty, toastTxt, 0xFFFFFFFF);
            }
        }
        app.present();
    }

    ctx.run.store(0);
    ctx.quit.store(1);
    if (thOk) { th.join(); }
    if (wOk) { wth.join(); }        // finishes a queued Auto state first
    if (kind != 0 && curSlot >= 0) {
        flushSave(&gb, &adv, kind, savePath.cstr(), true);
        if (G_RESUME != 0) { saveStateFile(curSlot, 0, kind, &gb, &adv); }
        saveThumb(curSlot, kind, &gb, &adv);
        LSECS[curSlot] = LSECS[curSlot] + (playAcc as int);
    }
    libSave();
    snd.close();
    ui.destroy();
    app.quit();
    return 0;
}
