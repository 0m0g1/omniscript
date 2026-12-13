// [emu] examples/programs/gb/emu/settings.os: user settings and the global buffers. Included by emu.os (textual paste, order matters).
// ---- settings ----
// Optional ROM to start straight into ("" = show the game library).
let ROM_PATH: char* = "";
// Data folder override ("" = portable "data" folder beside the exe, else %APPDATA%/OmniEmu).
let DATA_DIR: char* = "";
// PlayStation BIOS (512 KB), relative to the launch folder. If it is missing, PS1 programs use the small stand-in kernel.
let PS1_BIOS: char* = "examples/programs/gb/ps1/bios.bin";
let PAD_H: int = 190;         // height of the d-pad + A/B row of the on-screen pad panel (plus 8+8 padding)
let PAD_TOP_H: int = 96;      // the centre strip above it (shoulders, Select/Start); GB games only use 52 of it
// Space above the title bar for the Android status bar / camera cutout (the app draws edge to edge). Set by applyTheme() on
// Android from ANDROID_TOP_PAD; 0 elsewhere. Tune ANDROID_TOP_PAD if the bar still overlaps (or leaves a gap) on your phone.
let ANDROID_TOP_PAD: int = 52;
let ANDROID_BOTTOM_PAD: int = 48;   // space under the pad for the Android navigation bar (the app draws edge to edge)
let ANDROID_BOTTOM_PAD_NOW: int = 0;  // set to ANDROID_BOTTOM_PAD at start-up on Android
let TOP_PAD: int = 0;
let TB_H: int = 36;           // height of the custom title bar (TitleBar.os); pen.* coordinates are window-absolute, so add it to y
let ROW_H: int = 106;          // height of one library row
let LIST_Y: int = 52;         // y below the title bar where the library list starts (one chip row; the header lives in the title bar)

let RBUF: u8[2097152];
let SAVEBUF: u8[131072];
let RTCB: u8[16];
let PIX: u8[92160];
let PAL: u8[48];
let ICON: u8[2304];           // 24 x 24 RGBA theme-toggle icon (sun / moon), painted in code
let PSSHOW: u8[1228800];        // last finished PS1 frame (guarded by ctx.fm)
let PSW: int = 320;
let PSH: int = 240;
let BMPHDR: u8[54];
let BMPROW: u8[1920];          // 640 pixels x 3
let FFB: i16[8192];           // fast-forward audio: every 6th stereo sample of the frames run in one tick
