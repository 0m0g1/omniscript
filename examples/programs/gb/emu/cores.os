// [emu] examples/programs/gb/emu/cores.os: which core opens which file. Included by emu.os (textual paste, order matters).
// Each core lists its own file types (gbExtensions() etc.). A new core adds its list here, in coreOf() and in coreFilter().

// True when path ends in one of the ";" separated extensions in list (any letter case).
function extListed(list: char*, path: char*) => bool {
    let n: int = 0;
    while (path[n] != 0 as char) { n = n + 1; }
    let found: bool = false;
    let s: int = 0;
    while (!found && list[s] != 0 as char) {
        let len: int = 0;
        while (list[s + len] != 0 as char && (list[s + len] as int) != 59) { len = len + 1; }   // 59 = ';'
        if (len > 0 && n > len) {
            let same: bool = true;
            for (let i: int = 0; i < len; i = i + 1) {
                let c: int = path[n - len + i];
                if (c >= 65 && c <= 90) { c = c + 32; }
                if (c != (list[s + i] as int)) { same = false; }
            }
            found = same;
        }
        s = s + len;
        if (list[s] != 0 as char) { s = s + 1; }
    }
    return found;
}

// 0 = no core, 1 GB/GBC, 2 GBA, 3 PS1, 4 N64 (the same numbers loadGame returns).
function coreOf(path: char*) => int {
    if (extListed(GB.gbExtensions(), path)) { return 1; }
    if (extListed(GBA.gbaExtensions(), path)) { return 2; }
    if (extListed(PS1.ps1Extensions(), path)) { return 3; }
    if (extListed(N64.n64Extensions(), path)) { return 4; }
    return 0;
}

// Appends a list as dialog patterns: ".gb;.gbc" -> "*.gb;*.gbc".
function filterAdd(list: char*, out: Str.String*) => void {
    if (out.len > 0) { out.append(";"); }
    out.appendChar(42 as char);
    for (let i: int = 0; list[i] != 0 as char; i = i + 1) {
        out.appendChar(list[i]);
        if ((list[i] as int) == 59) { out.appendChar(42 as char); }
    }
}

// The Open ROM dialog filter, made from every core's list.
function coreFilter(out: Str.String*) => void {
    out.clear();
    filterAdd(GB.gbExtensions(), out);
    filterAdd(GBA.gbaExtensions(), out);
    filterAdd(PS1.ps1Extensions(), out);
    filterAdd(N64.n64Extensions(), out);
    out.append(";*.zip");                      // ROMs inside zips (archive.os)
}
