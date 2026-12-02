module Console = import "standard/1/Console.os";
// Same as t13 but WITHOUT main(). If file-level statements run here but not in t13,
// then defining main() makes the engine skip file-level code and global initializers.
// Want: both lines print, GC = 260.
const BASE: int = 0x100;
let GC: int = BASE + 4;
Console.println(`file level, no main: GC = ${GC}`);
