// docs/examples/gb/gba_state.os
//   .\bin\Release-windows-x86_64\Osengine.exe docs/examples/gb/gba_state.os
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
        if (i <= 5 || i % 60 == 0) {
            show("--- frame ", i as i64);
            show("pc ", adv.getPc());
            show("dispcnt ", adv.get16(0x04000000) as i64);
            show("ie ", adv.get16(0x04000200) as i64);
            show("if ", adv.iff as i64);
            show("ime ", adv.get16(0x04000208) as i64);
            show("irq handler ", adv.get32(0x03007FFC));
            show("bad ops ", adv.badOps as i64);
            show("last bad ", adv.lastBad);
            show("swi missing ", adv.swiMiss as i64);
            show("last swi ", adv.lastSwi as i64);
            Console.flush();
        }
    }
    return 0;
}
