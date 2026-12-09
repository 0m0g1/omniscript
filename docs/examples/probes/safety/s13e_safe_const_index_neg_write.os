// PROBE: negative constant index and constant-index write inside safe
// ASKS: two errors (a[-1] read, a[5] write)
// EXPECT-NOT-OUT: ran
module Console = import "standard/1/Console.os";

function main() => int {
    safe {
        let a: int[3];
        let x: int = a[-1];
        a[5] = 1;
    }
    Console.println("ran");
    return 0;
}
