// PROBE: S09c - do qualified enum patterns in `match` actually select the right arm? (S09a only showed they compile.)
// EXPECT-OUT: red
// EXPECT-OUT: green
// EXPECT-OUT: blue
module Console = import "standard/1/Console.os";

enum Color { Red, Green, Blue }

function name(c: Color) => void {
    match (c) {
        Color.Red => Console.println("red"),
        Color.Green => Console.println("green"),
        Color.Blue => Console.println("blue")
    }
}

function main() => int {
    name(Color.Red);
    name(Color.Green);
    name(Color.Blue);
    return 0;
}
