// EXPECT: runs; prints add=42 seven=7
module Console = import "standard/1/Console.os";

function add_blk(a: int, b: int) => int {
    return asm {
        code: "mov eax, ecx; add eax, edx";
        in ecx: a;
        in edx: b;
        out eax: int;
    };
}
function seven() => u8 {
    return asm { code: "mov al, 7"; out al: u8; };
}

function main() => int {
    Console.println(`add=${add_blk(40, 2)}`);
    Console.println(`seven=${seven() as int}`);
    return 0;
}
