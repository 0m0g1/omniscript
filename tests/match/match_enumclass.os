// EXPECT (enum class, qualified patterns only):
// idle
// run-or-stop
// run-or-stop
// done
module Console = import "standard/1/Console.os";

enum class State { Idle, Run, Stop }

function show(s: State) => void {
    match (s) {
        State.Idle => Console.println("idle"),
        State.Run, State.Stop => Console.println("run-or-stop"),
        _ => Console.println("other")
    }
}

function main() => int {
    show(State.Idle);
    show(State.Run);
    show(State.Stop);
    Console.println("done");
    return 0;
}
