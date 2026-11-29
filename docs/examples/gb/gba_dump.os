// docs/examples/gb/gba_dump.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_dump.os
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
    for (let i: int = 0; i < 600; i = i + 1) { adv.runFrame(280896); }

    // registers part-way through a frame, while the game is running its own code
    adv.runFrame(100000);
    Console.println("registers");
    for (let i: int = 0; i < 16; i = i + 1) { Console.println(adv.getReg(i)); }

    Console.println("code");
    let a: i64 = 0x080008A0;
    for (let i: int = 0; i < 48; i = i + 1) {
        Console.println(adv.get16(a) as i64);
        a = a + 2;
    }

    // the places the code above was called from
    Console.println("caller");
    a = (adv.getReg(14) & 4294967294) - 32;
    for (let i: int = 0; i < 32; i = i + 1) {
        Console.println(adv.get16(a) as i64);
        a = a + 2;
    }
    return 0;
}
