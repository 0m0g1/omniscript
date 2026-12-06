// EXPECT (plain enum, bare + qualified patterns):
// red
// green-or-blue
// green-or-blue
// qualified-blue
// other
// qualified-red-or-green
// done
module Console = import "standard/1/Console.os";

enum Color { Red, Green, Blue, Black }

function pick(c: Color) => void {
    match (c) {
        Red => Console.println("red"),
        Green, Blue => Console.println("green-or-blue"),
        _ => Console.println("other")
    }
}

function pickQ(c: Color) => void {
    match (c) {
        Color.Blue => Console.println("qualified-blue"),
        Color.Red, Color.Green => Console.println("qualified-red-or-green"),
        _ => Console.println("other")
    }
}

function main() => int {
    pick(Color.Red);
    pick(Color.Green);
    pick(Color.Blue);
    pickQ(Color.Blue);
    pick(Color.Black);
    pickQ(Color.Green);
    Console.println("done");
    return 0;
}
