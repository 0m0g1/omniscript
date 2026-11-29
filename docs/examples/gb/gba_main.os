// docs/examples/gb/gba_main.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_main.os
module Console = import "standard/1/Console.os";
module IO = import "standard/1/IO.os";
module GBA = import "gba.os";

let ROM_PATH: char* = r"docs\examples\gb\roms\Pokemon_ FireRed Version\Pokemon - FireRed Version (USA, Europe) (Rev 1).gba";

function show(name: char*, v: i64) => void {
    Console.print(name);
    Console.println(v);
}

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
    for (let i: int = 1; i <= 600; i = i + 1) {
        adv.runFrame(280896);
        if (i == 10 || i % 100 == 0) {
            show("--- frame ", i as i64);
            show("callback1 ", adv.get32(0x030030F0));
            show("callback2 ", adv.get32(0x030030F4));
            show("vblank callback ", adv.get32(0x030030FC));
            show("intr check ", adv.get16(0x0300310C) as i64);
            show("vblank counter ", adv.get32(0x03003114));
            show("state ", adv.get8(0x03003528) as i64);
            show("colour 0 ", adv.pal(0) as i64);
            show("dispcnt ", adv.get16(0x04000000) as i64);
            show("dispstat ", adv.get16(0x04000004) as i64);
            Console.flush();
        }
    }
    return 0;
}
