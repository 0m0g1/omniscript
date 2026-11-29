// docs/examples/gb/gba_regs.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_regs.os
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module GBA = import "gba.os";

let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";

function main() => int {
    let adv: GBA.GameBoyAdvance;
    let f: IO.File;
    if (!f.open(ROM_PATH, IO.MODE_READ)) {
        Console.println("could not open ROM");
        return 1;
    }
    let sz: i64 = f.size();
    let got: u64 = f.readBytes(adv.romPtr() as void*, sz as u64);
    f.close();
    if (!adv.romReady(got as int)) {
        Console.println("romReady failed");
        return 1;
    }
    for (let i: int = 0; i < 10; i = i + 1) { adv.runFrame(280896); }
    for (let i: int = 0; i < 16; i = i + 1) {
        Console.print("r");
        Console.println(i);
        Console.println(adv.getReg(i));
    }
    return 0;
}
