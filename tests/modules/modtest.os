module Console = import "standard/1/Console.os";
module A = import "tests/modules/mod_a.os";
module B = import "tests/modules/mod_b.os";

let M32: int = 999;

function main() => int {
    A.bump();
    A.fill(11);
    B.fill(22);
    Console.println(`A.M32=${A.M32} read=${A.read()} ptr=${A.viaPointer()}   expect 111 111 111`);
    Console.println(`B.M32=${B.M32} read=${B.read()} ptr=${B.viaPointer()}   expect 2 2 2`);
    Console.println(`BUF A=${A.first()} B=${B.first()}   expect 11 22`);
    Console.println(`shadow=${A.shadow()} A.M32=${A.M32}   expect 8 111`);
    Console.println(`main M32=${M32}   expect 999`);
    return 0;
}
