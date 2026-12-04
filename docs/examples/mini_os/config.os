// config.os - constants and shared globals for the mini OS.
// A const may now be initialised from another const (fixed 2026-12-03, p4_init), but keep plain literals anyway.
// Colors are plain ints (0x00RRGGBB); gfx.os converts to u32 when storing.
// Array sizes in other files are written as literals (16 = MAX_WIN, 64 = event ring); keep them in step.

const MAX_WIN: int = 16;
const TASKBAR_H: int = 32;
const TITLE_H: int = 24;
const MOUSE_MUL: int = 2;        // relative-mouse speed; raise/lower to taste

// App ids (ids 1..APP_COUNT are also the START menu order)
const APP_NONE: int = 0;
const APP_ABOUT: int = 1;
const APP_TERM: int = 2;
const APP_FILES: int = 3;
const APP_EDIT: int = 4;
const APP_MON: int = 5;
const APP_SET: int = 6;
const APP_GB: int = 7;
const APP_COUNT: int = 7;

// Event types
const EV_NONE: int = 0;
const EV_KEY: int = 1;     // a = unicode, b = scan code
const EV_MDOWN: int = 2;   // a = x, b = y, c = buttons
const EV_MUP: int = 3;
const EV_MMOVE: int = 4;

// UEFI scan codes (unicode == 0)
const KEY_UP: int = 1;
const KEY_DOWN: int = 2;
const KEY_RIGHT: int = 3;
const KEY_LEFT: int = 4;
const KEY_ESC: int = 23;

// Colors
const C_DESKTOP: int = 0x00182030;
const C_BAR: int = 0x002050C0;
const C_WHITE: int = 0x00FFFFFF;
const C_GREY: int = 0x00C0C0C0;
const C_DGREY: int = 0x00808080;
const C_BLACK: int = 0x00101010;
const C_TITLE_ACT: int = 0x002050C0;
const C_TITLE_OFF: int = 0x00606878;
const C_CLOSE: int = 0x00C03030;
const C_TERM_BG: int = 0x00101820;
const C_TERM_FG: int = 0x0040E070;
const C_MENU: int = 0x00E0E0E0;
const C_HILITE: int = 0x00A0C0F0;
const C_RED: int = 0x00B02020;

// Shared globals (set in one place, read everywhere)
let DIRTY: int = 1;        // 1 = recompose + present on the next frame
let TICKS: int = 0;        // frame loop counter (~100 per second, approximate)
let REQ_OPEN: int = 0;     // apps set this to an APP_* id; main opens it (apps never call wm.os)
let WIN_OPEN: int = 0;     // number of open windows (written by wm.os, read by apps)
