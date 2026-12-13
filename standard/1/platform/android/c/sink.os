// standard/1/platform/android/c/sink.os
// Android has no visible stdout. Text is collected into lines and sent to logcat.
// A line is emitted when a "\n" arrives (or on sinkFlush).

module C = import "standard/1/c/console.os";   // resolves to the Android console.os (has logWrite)

/// ANSI codes would show up as junk in logcat.
const defaultColor: bool = false;

let lineBuf: u8[2048];
let lineLen: int = 0;

function prioOf(level: int) => int {
    if (level >= 3) return 6;   // ERROR
    if (level == 2) return 5;   // WARN
    return 4;                   // INFO
}

function emit(level: int) => void {
    lineBuf[lineLen] = 0 as u8;
    C.logWrite(prioOf(level), "omniscript", lineBuf as char*);
    lineLen = 0;
}

function sinkWrite(level: int, s: char*) => void {
    let i: int = 0;
    let c: int = s[i] as int;
    while (c != 0) {
        if (c == 10) {
            emit(level);
        } else if (lineLen < 2047) {
            lineBuf[lineLen] = c as u8;
            lineLen = lineLen + 1;
        }
        i = i + 1;
        c = s[i] as int;
    }
}

/// Console.setLogging(): also silences the runtime's own logcat lines (window, EGL), which do not go through Console.
function sinkEnable(on: bool) => void { C.logEnable(on); }

function sinkFlush() => void { if (lineLen > 0) emit(1); }

/// No console input on Android: always end of file.
function sinkReadChar() => int { return -1; }
