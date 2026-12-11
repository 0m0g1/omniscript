// [emu] examples/programs/gb/emu/library_data.os: library globals and settings variables. Included by emu.os (textual paste, order matters).
// ================= game library (<data>/profiles/<n>/library.txt) =================
// one line per game:  plays|seconds|lastPlayedUnix|favourite|id|path      (settings are in settings.txt)
// Old format (gb_library.txt): first line "#pal|mute|pad|sort|filter+1", game lines without the id field; read only by the migration.
let LIB_FILE: char* = "";
let LPATH: u8[104000];         // 400 slots x 260 bytes
let LNAME: u8[19200];          // 400 slots x 48 bytes (display name)
let LID: u8[8000];             // 400 slots x 20 bytes: game id = 16 hex digits (hash of the ROM head + size)
let IDBUF: u8[16384];
let LPLAYS: int[400];
let LSECS: int[400];
let LLAST: int[400];
let LFAV: int[400];
let LPLAT: int[400];           // 0 GB, 1 GBC, 2 GBA, 3 PS1, 4 N64
let VIEW: int[400];            // library slots after filter + sort
let NUM: int[8];
let LIBBUF: u8[262144];
let TBUF: u8[153600];
let TEXI: u32[48];             // thumbnail images of the visible rows
let TEXS: int[48];             // which slot each of those images shows (-1 = none)
let LCOUNT: int = 0;
let SKIPPED: int = 0;          // games a folder scan could not add because the library was full
let VCOUNT: int = 0;
let G_PAL: int = 0;
let G_MUTE: int = 0;
let G_PAD: int = 1;
let G_SORT: int = 0;           // 0 recent, 1 A-Z, 2 most played
let G_MOUSE: bool = false;
let G_FILT: int = -1;          // -1 all, 0 GB, 1 GBC, 2 GBA, 3 favourites, 4 PS1, 5 N64
let G_RESUME: int = 1;         // 1 = reopening a game continues from its Auto state
let STSLOT: int = 1;           // state slot used by the quick save / load keys (0 = Auto, 1..7)
let ST_WHEN: int = 0;          // unix time read by loadStateThumb()
let TSTAMP: u8[4];
