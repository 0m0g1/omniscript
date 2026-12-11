// PROBE: the same calls outside safe
// ASKS: no error; prints ran
// EXPECT-OUT: ran
module Console = import "standard/1/Console.os";

extern "C" function malloc(n: usize) => void*;
extern "C" function free(p: void*) => void;

function main() => int {
    let p: void* = malloc(16);
    free(p);
    let v: volatile int = 1;
    Console.println("ran");
    return 0;
}
