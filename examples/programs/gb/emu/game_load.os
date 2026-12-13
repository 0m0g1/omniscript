// [emu] examples/programs/gb/emu/game_load.os: loadGame / flushSave. Included by emu.os (textual paste, order matters).
// Loads a ROM into the matching core. Returns 0 = failed, 1 = GB, 2 = GBA, 3 = PS1, 4 = N64. The caller sets savePath first (gameFile()).
function loadGame(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, path: char*, savePath: Str.String*) => int {
    let kind: int = 0;
    let core: int = coreOf(path);
    if (core == 3) {
        if (psStart(path)) {
            kind = 3;
            loadPs1Card(savePath.cstr());
        }
    } else if (core == 4) {
        if (n64Start(path)) {
            kind = 4;
            loadN64Save(savePath.cstr());
        }
    } else if (core == 2) {
        let n: int = loadGbaFile(adv, path);
        if (n > 0) {
            if (adv.romReady(n)) {
                loadGbaSave(adv, savePath.cstr());
                kind = 2;
            }
        }
    } else {
        let n: int = loadFile(path);
        if (n > 0) {
            if (gb.loadRom(RBUF, n)) {
                // don't carry the previous game's cart RAM over
                let p: u8* = gb.ramPtr();
                for (let i: int = 0; i < gb.ramBytes; i = i + 1) { p[i] = 0 as u8; }
                loadSave(gb, savePath.cstr());
                kind = 1;
            }
        }
    }
    return kind;
}

function flushSave(gb: GB.GameBoy*, adv: GBA.GameBoyAdvance*, kind: int, path: char*, force: bool) => bool {
    let w: bool = false;
    if (kind == 3) { w = syncPs1Card(path); }
    if (kind == 4) { w = syncN64Save(path); }
    if (kind == 1) { w = syncSave(gb, path, force); }
    if (kind == 2) { w = syncGbaSave(adv, path); }
    return w;
}
