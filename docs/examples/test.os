let G: char* = "";
function main(argc: int, argv: char**) => int {
    let c: int = G[0];     // global: type error?
    let l: char* = G;
    let d: int = l[0];     // local copy: works?
    return 0;
}