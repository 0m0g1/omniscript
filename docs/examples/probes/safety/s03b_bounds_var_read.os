// PROBE: S03b - variable index walks past the end of a fixed array (read).
// ASKS: silent garbage or crash, and how far past the end it goes before something happens.
module Console = import "standard/1/Console.os";

function main() => int {
    let a: int[4];
    a[0] = 10; a[1] = 11; a[2] = 12; a[3] = 13;
    for (let i: int = 0; i < 12; i = i + 1) {
        let v: int = a[i];
        Console.println(`a[${i}] = ${v}`);
        Console.flush();
    }
    return 0;
}
