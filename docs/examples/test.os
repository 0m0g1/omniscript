
module Console = import "standard/1/Console.os";

function main(argc: int, argv: char**) => i32 {
    let text: char* = "hello"
    Console.log(text);
    return 0;
}
