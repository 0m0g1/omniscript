// emu/browser.os: in-app file and folder browser. Android has no system file dialog (Dialogs.os returns "" there),
// so Add game and Scan folder open this screen instead. State and folder reading live here; the buttons are built
// and handled in emu.os (screen 5).

let BR_NAME: u8[48000];        // 400 entries x 120 bytes (file or folder name)
let BR_ISDIR: u8[400];
let BR_ORD: int[400];          // entry numbers in display order (folders first, then A-Z)
let BR_N: int = 0;
let BR_PATH: u8[520];          // folder being shown
let BR_OK: bool = true;        // the last load could open the folder
let BR_MODE: int = 0;          // 0 choose a game file, 1 choose a folder to scan
let BR_PAGE: int = 0;

function brPathC() => char* { return (&BR_PATH[0]) as char*; }
function brNameC(i: int) => char* { return (&BR_NAME[i * 120]) as char*; }

function brSetPath(p: char*) => void {
    let n: int = 0;
    let go: bool = true;
    while (go) {
        let c: int = p[n];
        if (c == 0 || n >= 518) {
            go = false;
        } else {
            BR_PATH[n] = c as u8;
            n = n + 1;
        }
    }
    BR_PATH[n] = 0 as u8;
}

// Folders first, then names A-Z ignoring case.
function brLess(a: int, b: int) => bool {
    let da: int = BR_ISDIR[a] as int;
    let db: int = BR_ISDIR[b] as int;
    if (da != db) { return da > db; }
    let k: int = 0;
    while (k < 119) {
        let ca: int = lc(BR_NAME[a * 120 + k] as int);
        let cb: int = lc(BR_NAME[b * 120 + k] as int);
        if (ca != cb) { return ca < cb; }
        if (ca == 0) { return false; }
        k = k + 1;
    }
    return false;
}

// Reads a folder into the lists above. Hidden entries are skipped; in game mode only folders and ROM-looking files stay.
function brLoad(path: char*) => void {
    brSetPath(path);
    BR_N = 0;
    BR_PAGE = 0;
    BR_OK = false;
    let es: L.List<Fs.Entry>;
    if (Fs.scan(path, &es)) {
        BR_OK = true;
        let n: int = es.len as int;
        for (let i: int = 0; i < n; i = i + 1) {
            let e: Fs.Entry* = es.ptr(i as u64);
            let nm: char* = e.name.cstr();
            let c0: int = nm[0];
            let keep: bool = (c0 != 46);
            if (keep && !e.isDir && BR_MODE == 1) { keep = false; }
            if (keep && !e.isDir && !isRomName(nm)) { keep = false; }
            if (keep && BR_N < 400) {
                let off: int = BR_N * 120;
                let k: int = 0;
                let go: bool = true;
                while (go) {
                    let c: int = nm[k];
                    if (c == 0 || k >= 119) {
                        go = false;
                    } else {
                        BR_NAME[off + k] = c as u8;
                        k = k + 1;
                    }
                }
                BR_NAME[off + k] = 0 as u8;
                if (e.isDir) { BR_ISDIR[BR_N] = 1 as u8; } else { BR_ISDIR[BR_N] = 0 as u8; }
                BR_ORD[BR_N] = BR_N;
                BR_N = BR_N + 1;
            }
        }
        Fs.freeEntries(&es);
    } else {
        Console.println("browser: cannot open folder");
        Console.println(path);
    }
    for (let i: int = 1; i < BR_N; i = i + 1) {
        let j: int = i;
        let go: bool = true;
        while (go && j > 0) {
            let x: int = BR_ORD[j];
            let y: int = BR_ORD[j - 1];
            if (brLess(x, y)) {
                BR_ORD[j] = y;
                BR_ORD[j - 1] = x;
                j = j - 1;
            } else {
                go = false;
            }
        }
    }
}

// Parent folder of BR_PATH ("/" stays "/").
function brGoUp() => void {
    let n: int = 0;
    while ((BR_PATH[n] as int) != 0) { n = n + 1; }
    while (n > 1 && (BR_PATH[n - 1] as int) == 47) { n = n - 1; }
    while (n > 1 && (BR_PATH[n - 1] as int) != 47) { n = n - 1; }
    if (n > 1) { n = n - 1; }
    BR_PATH[n] = 0 as u8;
}
