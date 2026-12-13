// standard/1/c/sink.os  (default / desktop)
// Where Console text goes. Levels: 0 = plain stdout, 1 = info, 2 = warn, 3 = error.
// Levels 2 and 3 go to stderr, the rest to stdout.

module C = import "standard/1/c/console.os";

/// Colored [info]/[warn]/[error] tags by default.
const defaultColor: bool = true;

function sinkWrite(level: int, s: char*) => void {
    if (level >= 2) {
        C.fflush(C.stdout());   // keep stdout/stderr ordering sane
        C.fputs(s, C.stderr());
    } else {
        C.fputs(s, C.stdout());
    }
}

/// Console.setLogging(): the desktop sink has nothing extra to switch (Console already stops sending text).
function sinkEnable(on: bool) => void { }

function sinkFlush() => void { C.fflush(C.stdout()); }

/// One byte from stdin, or -1 at end of file.
function sinkReadChar() => int { return C.fgetc(C.stdin()); }
