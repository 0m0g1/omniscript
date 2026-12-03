// t15_bare_case.os
// Closes: bare enum case labels (no `Mode.` prefix) in switch.
// Pass: all three cases route correctly.
// Fail patterns:
//   "Symbol 'Idle' could not be resolved" -> case labels never got the Patch 1/2 path
//   "Variable 'Idle' not found in scope"  -> case labels need the same inlining as GetVariable
module Console = import "standard/1/Console.os";

enum Mode { Idle, Run, Stop }

function classify(m: Mode) => int {
    let r: int = -1;
    switch (m) {
        case Idle: r = 10; break;
        case Run:  r = 20; break;
        case Stop: r = 30; break;
        default:   r = 99;
    }
    return r;
}

function main() => int {
    let a: int = classify(Mode.Idle);
    let b: int = classify(Mode.Run);
    let c: int = classify(Mode.Stop);
    if (a == 10) { Console.println("bare case Idle ok"); } else { Console.println("bare case Idle FAIL"); }
    if (b == 20) { Console.println("bare case Run ok");  } else { Console.println("bare case Run FAIL");  }
    if (c == 30) { Console.println("bare case Stop ok"); } else { Console.println("bare case Stop FAIL"); }
    return 0;
}